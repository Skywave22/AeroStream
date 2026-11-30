import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/player/aero_player.dart';
import '../../core/storage/settings_store.dart';
import '../../core/theme/aero_theme.dart';

/// Player screen — engine-agnostic chrome over VLC or MPV.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key, required this.url, required this.title, this.headers});
  final String url;
  final String title;
  final String? headers; // JSON-encoded headers, optional

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  AeroPlayer? _player;
  AeroPlaybackState _state = const AeroPlaybackState();
  StreamSubscription<AeroPlaybackState>? _sub;
  bool _controlsVisible = true;
  Timer? _hideTimer;

  Map<String, String> get _headers {
    final raw = widget.headers;
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, String>.from(decoded);
    } catch (_) {}
    return const {};
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final player = switch (ref.read(playerEngineProvider)) {
      PlayerEngineKind.vlc => VlcAeroPlayer(),
      PlayerEngineKind.mpv => MpvAeroPlayer(),
    };
    _player = player;
    try {
      await player.init();
      if (!mounted) return;
      _sub = player.states.listen((s) {
        if (mounted) setState(() => _state = s);
      });
      setState(() {});
      await player.open(widget.url, _headers);
      if (!mounted) return;
      await WakelockPlus.enable();
      _scheduleHide();
    } catch (e) {
      if (mounted) setState(() => _state = _state.copyWith(isBuffering: false, error: e.toString()));
    }
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _controlsVisible = false);
    });
  }

  void _poke() {
    setState(() => _controlsVisible = true);
    _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _sub?.cancel();
    _player?.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: GestureDetector(
          onTap: _poke,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (player != null) player.buildView(),
              if (_state.isBuffering)
                const Center(child: CircularProgressIndicator(color: Colors.white)),
              if (_state.error != null)
                Center(
                  child: Text('Playback error:\n${_state.error}',
                      textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                ),
              // Top bar
              AnimatedOpacity(
                opacity: _controlsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter, end: Alignment.bottomCenter,
                        colors: [Colors.black.withOpacity(0.7), Colors.transparent],
                      ),
                    ),
                    child: Row(children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: Text(widget.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                      Chip(
                        label: Text(ref.watch(playerEngineProvider).label,
                            style: const TextStyle(fontSize: 10, color: Colors.white)),
                        backgroundColor: Colors.white24,
                        side: BorderSide.none,
                      ),
                    ]),
                  ),
                ),
              ),
              // Bottom controls
              AnimatedOpacity(
                opacity: _controlsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter, end: Alignment.topCenter,
                        colors: [Colors.black.withOpacity(0.75), Colors.transparent],
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Slider(
                          value: _state.progress,
                          onChanged: (v) => player?.seek(
                            Duration(milliseconds: (v * _state.duration.inMilliseconds).round()),
                          ),
                        ),
                        Row(children: [
                          IconButton(
                            icon: Icon(_state.isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                                color: Colors.white, size: 40),
                            onPressed: () => _state.isPlaying ? player?.pause() : player?.play(),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_fmt(_state.position)} / ${_fmt(_state.duration)}',
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                          const Spacer(),
                          PopupMenuButton<double>(
                            icon: const Icon(Icons.speed_rounded, color: Colors.white),
                            onSelected: (v) => player?.setSpeed(v),
                            itemBuilder: (_) => [
                              for (final s in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                                PopupMenuItem(value: s, child: Text('${s}×')),
                            ],
                          ),
                          PopupMenuButton<String>(
                            icon: const Icon(Icons.high_quality_rounded, color: Colors.white),
                            onSelected: (v) => player?.setQuality(v),
                            itemBuilder: (_) => [
                              for (final q in ['Auto', '2160p', '1440p', '1080p', '720p', '480p'])
                                PopupMenuItem(value: q, child: Text(q)),
                            ],
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}

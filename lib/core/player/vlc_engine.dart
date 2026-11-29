part of 'aero_player.dart';

/// libvlc engine (default) via `vlc_player` 1.0.0.
///
/// Note: this is a part file — all imports live in `aero_player.dart`.
class VlcAeroPlayer implements AeroPlayer {
  VlcPlayerController? _controller;
  final _states = StreamController<AeroPlaybackState>.broadcast();
  AeroPlaybackState _state = const AeroPlaybackState();

  void _emit(AeroPlaybackState s) {
    _state = s;
    if (!_states.isClosed) _states.add(s);
  }

  @override
  Future<void> init() async {
    final c = VlcPlayerController();
    c.addListener(_onTick);
    _controller = c;
  }

  void _onTick() {
    final c = _controller;
    if (c == null) return;
    final v = c.value;
    _emit(_state.copyWith(
      isPlaying: v.isPlaying,
      isBuffering: v.isBuffering,
      position: v.position,
      duration: v.duration,
      speed: v.playbackSpeed,
    ));
  }

  @override
  Future<void> open(String url, Map<String, String> headers) async {
    final c = _controller;
    if (c == null) return;
    _emit(_state.copyWith(isBuffering: true));
    // Pre-attach calls are remembered by the controller (pendingMediaSource)
    // and applied when the widget attaches; autoPlay covers both paths.
    await c.setMedia(
      VlcMediaSource(uri: Uri.parse(url), httpHeaders: headers),
      autoPlay: true,
    );
  }

  @override
  Future<void> play() async {
    final c = _controller;
    if (c != null && c.isAttached) await c.play();
  }

  @override
  Future<void> pause() async {
    final c = _controller;
    if (c != null && c.isAttached) await c.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    final c = _controller;
    if (c != null && c.isAttached) await c.seekTo(position);
  }

  @override
  Future<void> setSpeed(double speed) async {
    final c = _controller;
    if (c != null && c.isAttached) await c.setPlaybackSpeed(speed);
  }

  @override
  Future<void> setQuality(String quality) async {
    // libvlc picks HLS variants automatically; quality is surfaced in UI.
    _emit(_state.copyWith(quality: quality));
  }

  @override
  Widget buildView() {
    final c = _controller;
    if (c == null) return const ColoredBox(color: Colors.black);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: VlcPlayer(
        controller: c,
        backgroundColor: Colors.black,
        fit: VlcVideoFit.contain,
      ),
    );
  }

  @override
  Stream<AeroPlaybackState> get states => _states.stream;

  @override
  Future<void> dispose() async {
    final c = _controller;
    if (c != null) {
      c.removeListener(_onTick);
      c.dispose(); // vlc_player 1.0.0: void, synchronous
    }
    _controller = null;
    await _states.close();
  }
}

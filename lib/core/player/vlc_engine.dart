part of 'aero_player.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:vlc_player/vlc_player.dart';

/// libvlc engine (default) via `vlc_player`.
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
    _controller = VlcPlayerController.network(
      '',
      hwAcc: HwAcc.full,
      options: VlcPlayerOptions(),
    );
    _controller!.addListener(_onTick);
  }

  void _onTick() {
    final c = _controller;
    if (c == null) return;
    _emit(_state.copyWith(
      isPlaying: c.value.isPlaying,
      isBuffering: c.value.isBuffering,
      position: c.value.position,
      duration: c.value.duration,
      speed: c.value.playbackSpeed,
    ));
  }

  @override
  Future<void> open(String url, Map<String, String> headers) async {
    final c = _controller;
    if (c == null) return;
    _emit(_state.copyWith(isBuffering: true));
    await c.setMediaFromNetwork(url, headers: headers);
    await c.play();
  }

  @override
  Future<void> play() => _controller?.play() ?? Future.value();
  @override
  Future<void> pause() => _controller?.pause() ?? Future.value();
  @override
  Future<void> seek(Duration position) =>
      _controller?.setTime(position.inMilliseconds) ?? Future.value();
  @override
  Future<void> setSpeed(double speed) =>
      _controller?.setPlaybackSpeed(speed) ?? Future.value();
  @override
  Future<void> setQuality(String quality) async {
    // libvlc picks HLS variants automatically; quality is surfaced in UI.
    _emit(_state.copyWith(quality: quality));
  }

  @override
  Widget buildView() {
    final c = _controller;
    if (c == null) return const ColoredBox(color: Colors.black);
    return VlcPlayer(
      controller: c,
      aspectRatio: 16 / 9,
      placeholder: const Center(child: CircularProgressIndicator()),
    );
  }

  @override
  Stream<AeroPlaybackState> get states => _states.stream;

  @override
  Future<void> dispose() async {
    _controller?.removeListener(_onTick);
    await _controller?.stopRendererScanning();
    await _controller?.dispose();
    await _states.close();
  }
}

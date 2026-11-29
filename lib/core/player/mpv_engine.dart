part of 'aero_player.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// libmpv engine via `media_kit` (alternative engine).
class MpvAeroPlayer implements AeroPlayer {
  Player? _player;
  VideoController? _video;
  final _states = StreamController<AeroPlaybackState>.broadcast();
  AeroPlaybackState _state = const AeroPlaybackState();
  final _subs = <StreamSubscription<dynamic>>[];

  void _emit(AeroPlaybackState s) {
    _state = s;
    if (!_states.isClosed) _states.add(s);
  }

  @override
  Future<void> init() async {
    final p = Player();
    _player = p;
    _video = VideoController(p);
    _subs.add(p.stream.playing.listen((v) => _emit(_state.copyWith(isPlaying: v))));
    _subs.add(p.stream.buffering.listen((v) => _emit(_state.copyWith(isBuffering: v))));
    _subs.add(p.stream.position.listen((v) => _emit(_state.copyWith(position: v))));
    _subs.add(p.stream.duration.listen((v) => _emit(_state.copyWith(duration: v))));
    _subs.add(p.stream.rate.listen((v) => _emit(_state.copyWith(speed: v))));
    _subs.add(p.stream.error.listen((e) => _emit(_state.copyWith(error: e.toString()))));
  }

  @override
  Future<void> open(String url, Map<String, String> headers) async {
    final p = _player;
    if (p == null) return;
    _emit(_state.copyWith(isBuffering: true));
    await p.open(Media(url, httpHeaders: headers));
  }

  @override
  Future<void> play() => _player?.play() ?? Future.value();
  @override
  Future<void> pause() => _player?.pause() ?? Future.value();
  @override
  Future<void> seek(Duration position) => _player?.seek(position) ?? Future.value();
  @override
  Future<void> setSpeed(double speed) => _player?.setRate(speed) ?? Future.value();
  @override
  Future<void> setQuality(String quality) async {
    _emit(_state.copyWith(quality: quality));
  }

  @override
  Widget buildView() {
    final v = _video;
    if (v == null) return const ColoredBox(color: Colors.black);
    return Video(controller: v);
  }

  @override
  Stream<AeroPlaybackState> get states => _states.stream;

  @override
  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _player?.dispose();
    await _states.close();
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:vlc_player/vlc_player.dart';

import '../storage/settings_store.dart';

part 'vlc_engine.dart';
part 'mpv_engine.dart';

/// Unified playback state both engines report into.
class AeroPlaybackState {
  const AeroPlaybackState({
    this.isPlaying = false,
    this.isBuffering = true,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.quality = 'Auto',
    this.error,
  });
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final double speed;
  final String quality;
  final String? error;

  double get progress => duration.inMilliseconds <= 0
      ? 0
      : (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);

  AeroPlaybackState copyWith({
    bool? isPlaying, bool? isBuffering, Duration? position,
    Duration? duration, double? speed, String? quality, String? error,
  }) =>
      AeroPlaybackState(
        isPlaying: isPlaying ?? this.isPlaying,
        isBuffering: isBuffering ?? this.isBuffering,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        speed: speed ?? this.speed,
        quality: quality ?? this.quality,
        error: error ?? this.error,
      );
}

/// One interface, two engines (libvlc default, libmpv alternative).
abstract class AeroPlayer {
  Future<void> init();
  Future<void> open(String url, Map<String, String> headers);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> setQuality(String quality);
  Future<void> dispose();
  Widget buildView();
  Stream<AeroPlaybackState> get states;
}

/// Factory — picks the engine from Settings (default: VLC).
final aeroPlayerProvider = Provider<AeroPlayer>((ref) {
  final kind = ref.watch(playerEngineProvider);
  return switch (kind) {
    PlayerEngineKind.vlc => VlcAeroPlayer(),
    PlayerEngineKind.mpv => MpvAeroPlayer(),
  };
});

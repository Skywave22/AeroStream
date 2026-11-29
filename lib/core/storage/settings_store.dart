import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Player engine choice — libvlc is the default.
enum PlayerEngineKind { vlc, mpv }

extension PlayerEngineKindX on PlayerEngineKind {
  String get label => switch (this) { PlayerEngineKind.vlc => 'VLC (libvlc)', PlayerEngineKind.mpv => 'MPV (libmpv)' };
  String get key => name;
}

/// Typed access to the `settings` Hive box.
class SettingsStore {
  SettingsStore(this._box);
  final Box _box;

  static const _kEngine = 'player_engine';
  static const _kQuality = 'preferred_quality';
  static const _kSpeed = 'playback_speed';
  static const _kResume = 'resume_playback';
  static const _kTheme = 'theme_mode';

  PlayerEngineKind get playerEngine => PlayerEngineKind.values.firstWhere(
        (e) => e.key == _box.get(_kEngine),
        orElse: () => PlayerEngineKind.vlc,
      );
  Future<void> setPlayerEngine(PlayerEngineKind v) => _box.put(_kEngine, v.key);

  String get preferredQuality => _box.get(_kQuality) ?? 'Auto';
  Future<void> setPreferredQuality(String v) => _box.put(_kQuality, v);

  double get playbackSpeed => (_box.get(_kSpeed) as num?)?.toDouble() ?? 1.0;
  Future<void> setPlaybackSpeed(double v) => _box.put(_kSpeed, v);

  bool get resumePlayback => _box.get(_kResume) ?? true;
  Future<void> setResumePlayback(bool v) => _box.put(_kResume, v);

  String get themeMode => _box.get(_kTheme) ?? 'system';
  Future<void> setThemeMode(String v) => _box.put(_kTheme, v);
}

final settingsStoreProvider = Provider<SettingsStore>((ref) {
  throw UnimplementedError('Override in main() after Hive.initFlutter()');
});

final playerEngineProvider = StateProvider<PlayerEngineKind>((ref) {
  return ref.watch(settingsStoreProvider).playerEngine;
});

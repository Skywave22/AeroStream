import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:media_kit/media_kit.dart';

import 'app.dart';
import 'core/storage/settings_store.dart';
import 'src/rust/frb_generated.dart' as rust;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // libmpv (media_kit) must be initialised before any Player is created.
  MediaKit.ensureInitialized();

  // Rust core (QuickJS plugin host). Falls back gracefully when the native
  // library is not built (e.g. pure-Dart tests) — plugin calls then surface
  // a structured error instead of crashing.
  try {
    await rust.RustLib.init();
  } catch (_) {
    // CocoaPods can place the force-loaded Rust library in its own framework.
    // Try its embedded absolute path, then process symbols for static builds.
    if (Platform.isIOS || Platform.isMacOS) {
      try {
        final executableDir = File(Platform.resolvedExecutable).parent.path;
        final frameworks = Platform.isMacOS
            ? '$executableDir/../Frameworks'
            : '$executableDir/Frameworks';
        await rust.RustLib.init(
          externalLibrary: ExternalLibrary.open(
            '$frameworks/aerostream_core.framework/aerostream_core',
          ),
        );
      } catch (_) {
        try {
          await rust.RustLib.init(
            externalLibrary: ExternalLibrary.process(iKnowHowToUseIt: true),
          );
        } catch (_) {}
      }
    }
  }

  await Hive.initFlutter();
  final settingsBox = await Hive.openBox('settings');
  await Hive.openBox('plugins');
  await Hive.openBox('library');

  runApp(
    ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(SettingsStore(settingsBox)),
      ],
      child: const AeroStreamApp(),
    ),
  );
}

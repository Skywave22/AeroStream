import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/aero_router.dart';
import 'core/theme/aero_theme.dart';

class AeroStreamApp extends ConsumerWidget {
  const AeroStreamApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        final scheme = darkDynamic ??
            ColorScheme.fromSeed(seedColor: AeroColors.seed, brightness: Brightness.dark);
        return MaterialApp.router(
          title: 'AeroStream',
          debugShowCheckedModeBanner: false,
          theme: AeroTheme.dark(scheme),
          routerConfig: aeroRouter,
        );
      },
    );
  }
}

import 'dart:io';

import 'package:aerostream/core/plugins/plugin_engine.dart';
import 'package:aerostream/core/plugins/plugin_models.dart';
import 'package:aerostream/features/home/home_screen.dart';
import 'package:aerostream/features/search/search_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

class FakeEngine extends PluginEngine {
  FakeEngine() : super(Dio());
  final calls = <String>[];
  @override
  Future<Map<String, List<MultimediaItem>>> getHome(InstalledPlugin plugin) async {
    calls.add('home:${plugin.manifest.packageName}');
    return {};
  }
  @override
  Future<List<MultimediaItem>> search(InstalledPlugin plugin, String query) async {
    calls.add('search:${plugin.manifest.packageName}:$query');
    return [MultimediaItem(title: 'Result ${plugin.manifest.name}', url: 'https://example.test/movie')];
  }
}

InstalledPluginsNotifier plugins() {
  final notifier = InstalledPluginsNotifier();
  for (final id in ['one', 'two']) {
    notifier.add(InstalledPlugin(manifest: PluginManifest(packageName: id, name: id), skyPath: '', repoUrl: ''));
  }
  return notifier;
}

void main() {
  test('installed plugins and selection persist across notifier recreation', () async {
    final dir = await Directory.systemTemp.createTemp('aerostream-test-');
    Hive.init(dir.path);
    await Hive.openBox('plugins');
    try {
      final installed = InstalledPluginsNotifier();
      installed.add(InstalledPlugin(manifest: const PluginManifest(packageName: 'one', name: 'One'), skyPath: '/plugin.sky', repoUrl: 'repo'));
      SelectedProviderNotifier().select('one');
      expect(InstalledPluginsNotifier().state.single.manifest.name, 'One');
      expect(SelectedProviderNotifier().state, 'one');
    } finally {
      await Hive.close();
      await dir.delete(recursive: true);
    }
  });
  testWidgets('Home loads only the selected provider', (tester) async {
    final engine = FakeEngine();
    await tester.pumpWidget(ProviderScope(overrides: [
      pluginEngineProvider.overrideWithValue(engine),
      installedPluginsProvider.overrideWith((ref) => plugins()),
    ], child: const MaterialApp(home: HomeScreen())));
    expect(engine.calls, isEmpty);
    await tester.tap(find.text('Select provider').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('two').last);
    await tester.pumpAndSettle();
    expect(engine.calls, ['home:two']);
    expect(find.text('No content returned by this provider.'), findsOneWidget);
  });

  testWidgets('Home search is scoped and bottom search reaches all providers', (tester) async {
    final engine = FakeEngine();
    final scope = ProviderScope(overrides: [
      pluginEngineProvider.overrideWithValue(engine),
      installedPluginsProvider.overrideWith((ref) => plugins()),
    ], child: const MaterialApp(home: SearchScreen(providerId: 'two')));
    await tester.pumpWidget(scope);
    await tester.enterText(find.byType(TextField), 'movie');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(engine.calls, ['search:two:movie']);
    expect(find.text('Result two'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    engine.calls.clear();
    await tester.pumpWidget(ProviderScope(overrides: [
      pluginEngineProvider.overrideWithValue(engine),
      installedPluginsProvider.overrideWith((ref) => plugins()),
    ], child: const MaterialApp(home: SearchScreen())));
    await tester.enterText(find.byType(TextField), 'movie');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(engine.calls.toSet(), {'search:one:movie', 'search:two:movie'});
  });
}

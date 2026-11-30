import 'dart:convert';
import 'dart:io';

import 'package:aerostream/core/plugins/plugin_engine.dart';
import 'package:aerostream/core/plugins/plugin_models.dart';
import 'package:aerostream/src/rust/frb_generated.dart';
import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final nativeEnabled = Platform.environment['AERO_NATIVE_TEST'] == '1';
  test('generated Dart bindings run a packaged SkyStream plugin end to end', () async {
    await RustLib.init(); // Exercise the same default loader as the app.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final base = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'status': 'ok', 'data': {'movies': [
        {'title': 'Fixture Movie', 'url': '$base/movies/fixture-2024', 'slug': 'fixture-2024', 'year': 2024, 'rating': 8}
      ]}}));
      await request.response.close();
    });
    final temp = await Directory.systemTemp.createTemp('aerostream-native-');
    try {
      final input = File(Platform.environment['AERO_TEST_YTS_SKY']!).readAsBytesSync();
      final original = ZipDecoder().decodeBytes(input);
      final archive = Archive();
      for (final file in original.files) {
        if (!file.isFile) continue;
        final List<int> bytes = file.content as List<int>;
        if (file.name == 'plugin.json') {
          final manifest = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
          manifest['baseUrl'] = base;
          final encoded = utf8.encode(jsonEncode(manifest));
          archive.addFile(ArchiveFile(file.name, encoded.length, encoded));
        } else {
          archive.addFile(ArchiveFile(file.name, bytes.length, bytes));
        }
      }
      final path = '${temp.path}/yts.sky';
      await File(path).writeAsBytes(ZipEncoder().encode(archive)!);
      final plugin = InstalledPlugin(
        manifest: PluginManifest(packageName: 'dev.akash.stars.yts', name: 'YTS', baseUrl: base),
        skyPath: path, repoUrl: '',
      );
      final engine = PluginEngine(Dio());
      final home = await engine.getHome(plugin);
      expect(home['Latest Movies']?.first.title, 'Fixture Movie');
      final search = await engine.search(plugin, 'fixture');
      expect(search.first.title, 'Fixture Movie');
      final details = await engine.load(plugin, '$base/movies/fixture-2024');
      expect(details?.episodes.first.name, 'Full Movie');
    } finally {
      await server.close(force: true);
      await temp.delete(recursive: true);
    }
  }, skip: !nativeEnabled, timeout: const Timeout(Duration(minutes: 2)));
}

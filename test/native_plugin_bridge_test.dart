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
  setUpAll(() async { if (nativeEnabled) await RustLib.init(); });
  test('generated Dart bindings run a packaged SkyStream plugin end to end', () async {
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
  test('other packaged SkyStream providers return content through generated bindings', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final base = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      final path = request.uri.path;
      if (path.startsWith('/domains')) {
        request.response.write('{}');
      } else if (path.startsWith('/tmdb')) {
        request.response.write('{"results":[]}');
      } else if (path.startsWith('/pingora') || path.contains('search.php')) {
        request.response.write(jsonEncode({'hits': [{'document': {
          'post_title':'Fixture Movie', 'permalink':'$base/movie', 'post_thumbnail':'$base/poster.jpg', 'category':[]
        }}]}));
      } else {
        request.response.write('''
          <html><body>
          <div class="card-grid"><a href="/movie"><h3>Fixture Movie</h3><img src="/poster.jpg"></a></div>
          <div id="moviesGridMain"><a href="/movie"><p>Fixture Movie</p><img src="/poster.jpg"></a></div>
          <ul class="recent-movies"><li class="thumb"><figure><a href="/movie"><img src="/poster.jpg"></a></figure><figcaption><a href="/movie">Fixture Movie</a></figcaption></li></ul>
          </body></html>''');
      }
      await request.response.close();
    });
    final temp = await Directory.systemTemp.createTemp('aerostream-providers-');
    try {
      final engine = PluginEngine(Dio());
      for (final name in ['4khd', 'hdhub4u', 'moviesdrive']) {
        final bytes = await File('${Platform.environment['AERO_FIXTURE_DIR']}/$name.sky').readAsBytes();
        final input = ZipDecoder().decodeBytes(bytes);
        final output = Archive();
        for (final entry in input.files) {
          if (!entry.isFile) continue;
          List<int> content = entry.content as List<int>;
          if (entry.name == 'plugin.json') {
            final manifest = jsonDecode(utf8.decode(content)) as Map<String, dynamic>;
            manifest['baseUrl'] = base;
            content = utf8.encode(jsonEncode(manifest));
          } else if (entry.name == 'plugin.js') {
            // Route the official script's external dependencies to local fixtures.
            var script = utf8.decode(content);
            for (final url in [
              'https://raw.githubusercontent.com/phisher98/TVVVV/refs/heads/main/domains.json',
              'https://raw.githubusercontent.com/SaurabhKaperwan/Utils/refs/heads/main/urls.json',
            ]) { script = script.replaceAll(url, '$base/domains'); }
            script = script.replaceAll('https://api.themoviedb.org/3', '$base/tmdb');
            script = script.replaceAll('https://search.pingora.fyi', '$base/pingora');
            content = utf8.encode(script);
          }
          output.addFile(ArchiveFile(entry.name, content.length, content));
        }
        final path = '${temp.path}/$name.sky';
        await File(path).writeAsBytes(ZipEncoder().encode(output)!);
        final plugin = InstalledPlugin(manifest: PluginManifest(packageName: name, name: name), skyPath: path, repoUrl: '');
        final home = await engine.getHome(plugin);
        expect(home.values.expand((items) => items).any((item) => item.title == 'Fixture Movie'), isTrue, reason: '$name Home');
        final search = await engine.search(plugin, 'fixture');
        expect(search.any((item) => item.title == 'Fixture Movie'), isTrue, reason: '$name search');
      }
    } finally {
      await server.close(force: true);
      await temp.delete(recursive: true);
    }
  }, skip: !nativeEnabled, timeout: const Timeout(Duration(minutes: 3)));

}

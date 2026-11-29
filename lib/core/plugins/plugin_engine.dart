import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'plugin_models.dart';

/// Installed plugin record (persisted in Hive `plugins` box).
class InstalledPlugin {
  const InstalledPlugin({
    required this.manifest,
    required this.skyPath,
    required this.repoUrl,
    this.enabled = true,
    this.selectedDomain,
    this.disabledProviders = const {},
  });
  final PluginManifest manifest;
  final String skyPath;
  final String repoUrl;
  final bool enabled;
  final String? selectedDomain;
  final Map<String, bool> disabledProviders;

  Map<String, dynamic> toJson() => {
        'manifest': {
          'packageName': manifest.packageName, 'name': manifest.name,
          'version': manifest.version, 'baseUrl': manifest.baseUrl,
          'description': manifest.description, 'authors': manifest.authors,
          'languages': manifest.languages, 'categories': manifest.categories,
          'domains': manifest.domains.map((d) => d.toJson()).toList(),
          'providers': manifest.providers
              .map((p) => {'id': p.id, 'name': p.name, 'baseUrl': p.baseUrl})
              .toList(),
          'iconUrl': manifest.iconUrl,
        },
        'skyPath': skyPath, 'repoUrl': repoUrl, 'enabled': enabled,
        'selectedDomain': selectedDomain, 'disabledProviders': disabledProviders,
      };

  factory InstalledPlugin.fromJson(Map<String, dynamic> j) => InstalledPlugin(
        manifest: PluginManifest.fromJson(Map<String, dynamic>.from(j['manifest'])),
        skyPath: j['skyPath'] ?? '',
        repoUrl: j['repoUrl'] ?? '',
        enabled: j['enabled'] ?? true,
        selectedDomain: j['selectedDomain'],
        disabledProviders: Map<String, bool>.from(j['disabledProviders'] ?? const {}),
      );

  InstalledPlugin copyWith({bool? enabled, String? selectedDomain, Map<String, bool>? disabledProviders}) =>
      InstalledPlugin(
        manifest: manifest, skyPath: skyPath, repoUrl: repoUrl,
        enabled: enabled ?? this.enabled,
        selectedDomain: selectedDomain ?? this.selectedDomain,
        disabledProviders: disabledProviders ?? this.disabledProviders,
      );
}

/// Calls plugin JS through the Rust QuickJS host.
///
/// The Rust side (`run_plugin_function`) unpacks the `.sky`, injects the
/// manifest (with the user's selected domain / provider), and returns the
/// `{ success, data }` envelope as JSON. Until the FRB bindings are
/// generated (`flutter_rust_bridge_codegen`), this falls back to a clear
/// "core not built" error so the UI stays usable in pure-Dart contexts.
class PluginEngine {
  PluginEngine(this._dio);
  final Dio _dio;

  Future<PluginResult<dynamic>> call(
    InstalledPlugin plugin,
    String function, [
    String? arg,
  ]) async {
    final bytes = await File(plugin.skyPath).readAsBytes();
    // TODO: replace with generated FRB call once codegen runs:
    //   final raw = await rust_api.runPluginFunction(
    //     skyBytes: bytes, function: function, arg: arg);
    //   final json = jsonDecode(raw);
    // Until then, surface a structured error instead of crashing.
    throw UnimplementedError(
      'Rust core bindings not generated yet. Run: '
      'flutter_rust_bridge_codegen generate (function=$function, ${bytes.length} bytes)',
    );
  }

  Future<Map<String, List<MultimediaItem>>> getHome(InstalledPlugin plugin) async {
    final res = await call(plugin, 'getHome');
    if (!res.success || res.data is! Map) return {};
    final data = Map<String, dynamic>.from(res.data as Map);
    return data.map(
      (k, v) => MapEntry(
        k,
        (v as List? ?? const [])
            .map((e) => MultimediaItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      ),
    );
  }

  Future<List<MultimediaItem>> search(InstalledPlugin plugin, String query) async {
    final res = await call(plugin, 'search', query);
    if (!res.success || res.data is! List) return [];
    return (res.data as List)
        .map((e) => MultimediaItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<MultimediaItem?> load(InstalledPlugin plugin, String url) async {
    final res = await call(plugin, 'load', url);
    if (!res.success || res.data is! Map) return null;
    return MultimediaItem.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<List<StreamResult>> loadStreams(InstalledPlugin plugin, String url) async {
    final res = await call(plugin, 'loadStreams', url);
    if (!res.success || res.data is! List) return [];
    return (res.data as List)
        .map((e) => StreamResult.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Download a `.sky` file and return its local path.
  Future<String> downloadSky(String url, String packageName) async {
    final dir = await getApplicationDocumentsDirectory();
    final path = '${dir.path}/plugins/$packageName.sky';
    await File(path).parent.create(recursive: true);
    final resp = await _dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    await File(path).writeAsBytes(resp.data ?? const []);
    return path;
  }
}

final pluginEngineProvider = Provider<PluginEngine>((ref) {
  return PluginEngine(Dio());
});

/// Installed plugins (Hive-backed list, refreshed by Extensions screen).
final installedPluginsProvider = StateProvider<List<InstalledPlugin>>((ref) => const []);

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../../src/rust/api.dart' as rust;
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

/// Calls plugin JS through the Rust QuickJS host
/// (`run_plugin_function` in `rust/aerostream_core/src/api.rs`).
class PluginEngine {
  PluginEngine(this._dio);
  final Dio _dio;

  Future<PluginResult<dynamic>> call(
    InstalledPlugin plugin,
    String function, [
    String? arg,
  ]) async {
    try {
      final bytes = await File(plugin.skyPath).readAsBytes();
      final raw = await rust.runPluginFunction(
        skyBytes: bytes,
        function: function,
        arg: arg,
      );
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return PluginResult<dynamic>(
        success: json['success'] ?? false,
        data: json['data'],
        errorCode: json['errorCode'] ?? '',
        message: json['message'] ?? '',
      );
    } catch (e) {
      // Stub bindings throw RustCoreUnavailable; malformed JSON also lands
      // here. Surface a structured error instead of crashing the caller.
      return PluginResult<dynamic>(
        success: false,
        data: null,
        errorCode: 'BRIDGE',
        message: '$e',
      );
    }
  }

  Future<Map<String, List<MultimediaItem>>> getHome(InstalledPlugin plugin) async {
    final res = await call(plugin, 'getHome');
    _checkResult(res);
    if (res.data is! Map) throw const FormatException('Invalid home response');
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
    _checkResult(res);
    if (res.data is! List) throw const FormatException('Invalid search response');
    return (res.data as List)
        .map((e) => MultimediaItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<MultimediaItem?> load(InstalledPlugin plugin, String url) async {
    final res = await call(plugin, 'load', url);
    _checkResult(res);
    if (res.data is! Map) throw const FormatException('Invalid details response');
    return MultimediaItem.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<List<StreamResult>> loadStreams(InstalledPlugin plugin, String url) async {
    final res = await call(plugin, 'loadStreams', url);
    _checkResult(res);
    if (res.data is! List) throw const FormatException('Invalid streams response');
    return (res.data as List)
        .map((e) => StreamResult.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  void _checkResult(PluginResult<dynamic> result) {
    if (!result.success) {
      throw PluginException(result.errorCode, result.message);
    }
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

class PluginException implements Exception {
  const PluginException(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => message.isNotEmpty ? message : 'Plugin error: $code';
}

/// Selected Home provider is persisted by package name, not display name.
class SelectedProviderNotifier extends StateNotifier<String?> {
  SelectedProviderNotifier() : super(_load());
  static String? _load() {
    try { return Hive.box('plugins').get('selectedProvider') as String?; }
    catch (_) { return null; }
  }
  void select(String? packageName) {
    state = packageName;
    try { Hive.box('plugins').put('selectedProvider', packageName); } catch (_) {}
  }
}

final selectedProviderProvider = StateNotifierProvider<SelectedProviderNotifier, String?>(
  (ref) => SelectedProviderNotifier(),
);

final pluginEngineProvider = Provider<PluginEngine>((ref) {
  return PluginEngine(Dio());
});

/// Installed plugins — Hive-persisted (`plugins` box, key `installed`).
class InstalledPluginsNotifier extends StateNotifier<List<InstalledPlugin>> {
  InstalledPluginsNotifier() : super(_load());

  static List<InstalledPlugin> _load() {
    try {
      final box = Hive.box('plugins');
      final raw = box.get('installed') as List? ?? const [];
      return raw
          .map((e) => InstalledPlugin.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  void _persist() {
    try {
      Hive.box('plugins').put('installed', state.map((p) => p.toJson()).toList());
    } catch (_) {}
  }

  void add(InstalledPlugin plugin) {
    state = [...state.where((p) => p.manifest.packageName != plugin.manifest.packageName), plugin];
    _persist();
  }

  void setEnabled(String packageName, bool enabled) {
    state = [
      for (final p in state)
        p.manifest.packageName == packageName ? p.copyWith(enabled: enabled) : p,
    ];
    _persist();
  }

  void remove(String packageName) {
    state = state.where((p) => p.manifest.packageName != packageName).toList();
    _persist();
  }
}

final installedPluginsProvider =
    StateNotifierProvider<InstalledPluginsNotifier, List<InstalledPlugin>>(
  (ref) => InstalledPluginsNotifier(),
);

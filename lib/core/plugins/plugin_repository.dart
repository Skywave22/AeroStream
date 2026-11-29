import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'plugin_models.dart';

/// Repository client: `repo.json` → `pluginLists[]` → `plugins.json`.
class PluginRepository {
  PluginRepository(this._dio);
  final Dio _dio;

  Future<RepoManifest> fetchRepo(String repoJsonUrl) async {
    final resp = await _dio.get(repoJsonUrl);
    final json = resp.data is String ? jsonDecode(resp.data as String) : resp.data;
    return RepoManifest.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<List<PluginManifest>> fetchPluginList(String pluginsJsonUrl) async {
    final resp = await _dio.get(pluginsJsonUrl);
    final json = resp.data is String ? jsonDecode(resp.data as String) : resp.data;
    final list = json is List ? json : (json as Map)['plugins'] ?? const [];
    return (list as List)
        .map((e) => PluginManifest.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// The official SkyStream plugin repository — works out of the box.
  static const officialRepo =
      'https://raw.githubusercontent.com/akashdh11/skystream-plugins/main/repo.json';
}

final pluginRepositoryProvider = Provider<PluginRepository>((ref) => PluginRepository(Dio()));

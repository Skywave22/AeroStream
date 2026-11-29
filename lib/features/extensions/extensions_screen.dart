import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/plugins/plugin_engine.dart';
import '../../core/plugins/plugin_models.dart';
import '../../core/plugins/plugin_repository.dart';

/// Extensions: add repositories, browse plugins, install / enable / disable.
class ExtensionsScreen extends ConsumerStatefulWidget {
  const ExtensionsScreen({super.key});
  @override
  ConsumerState<ExtensionsScreen> createState() => _ExtensionsScreenState();
}

class _ExtensionsScreenState extends ConsumerState<ExtensionsScreen> {
  final _urlController = TextEditingController();
  List<PluginManifest> _available = const [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _fetchRepo() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(pluginRepositoryProvider);
      final manifest = await repo.fetchRepo(url);
      final all = <PluginManifest>[];
      for (final listUrl in manifest.pluginLists) {
        all.addAll(await repo.fetchPluginList(listUrl));
      }
      if (mounted) setState(() => _available = all);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _install(PluginManifest manifest) async {
    final url = manifest.url;
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This plugin has no download URL.')),
      );
      return;
    }
    try {
      final engine = ref.read(pluginEngineProvider);
      final path = await engine.downloadSky(url, manifest.packageName);
      final installed = ref.read(installedPluginsProvider);
      ref.read(installedPluginsProvider.notifier).state = [
        ...installed,
        InstalledPlugin(manifest: manifest, skyPath: path, repoUrl: _urlController.text.trim()),
      ];
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${manifest.name} installed')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Install failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final installed = ref.watch(installedPluginsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Extensions')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _urlController,
            decoration: InputDecoration(
              hintText: 'Repository URL (repo.json)',
              prefixIcon: const Icon(Icons.link_rounded),
              suffixIcon: IconButton(
                icon: const Icon(Icons.download_rounded),
                onPressed: _loading ? null : _fetchRepo,
              ),
            ),
            onSubmitted: (_) => _fetchRepo(),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              _urlController.text = PluginRepository.officialRepo;
              _fetchRepo();
            },
            icon: const Icon(Icons.star_rounded),
            label: const Text('Use the official SkyStream repository'),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (_available.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Available plugins', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            for (final m in _available)
              ListTile(
                leading: const Icon(Icons.extension_rounded),
                title: Text(m.name),
                subtitle: Text([m.description, m.categories.join(', ')].where((s) => s.isNotEmpty).join(' · ')),
                trailing: FilledButton(
                  onPressed: () => _install(m),
                  child: const Text('Install'),
                ),
              ),
          ],
          const SizedBox(height: 24),
          Text('Installed', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (installed.isEmpty) const ListTile(title: Text('No plugins installed yet.')),
          for (final p in installed)
            SwitchListTile(
              title: Text(p.manifest.name),
              subtitle: Text('v${p.manifest.version} · ${p.manifest.baseUrl}'),
              value: p.enabled,
              onChanged: (v) {
                final list = ref.read(installedPluginsProvider);
                ref.read(installedPluginsProvider.notifier).state = [
                  for (final e in list) e.manifest.packageName == p.manifest.packageName ? e.copyWith(enabled: v) : e,
                ];
              },
            ),
        ],
      ),
    );
  }
}

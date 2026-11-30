import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/plugins/plugin_engine.dart';
import '../../core/plugins/plugin_models.dart';

/// The bottom tab searches all enabled providers; Home opens a scoped search.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.providerId});
  final String? providerId;
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';
  bool _searching = false;
  int _request = 0;
  final Map<String, List<MultimediaItem>> _results = {};
  final Map<String, String> _errors = {};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final q = _controller.text.trim();
    if (q.isEmpty) return;
    final request = ++_request;
    final plugins = ref.read(installedPluginsProvider).where((p) => p.enabled &&
        (widget.providerId == null || p.manifest.packageName == widget.providerId)).toList();
    setState(() {
      _query = q;
      _searching = plugins.isNotEmpty;
      _results.clear();
      _errors.clear();
    });
    final engine = ref.read(pluginEngineProvider);
    await Future.wait(plugins.map((plugin) async {
      try {
        final items = await engine.search(plugin, q);
        if (mounted && request == _request) {
          setState(() => _results[plugin.manifest.packageName] = items);
        }
      } catch (e) {
        if (mounted && request == _request) {
          setState(() => _errors[plugin.manifest.packageName] = e.toString());
        }
      }
    }));
    if (mounted && request == _request) setState(() => _searching = false);
  }

  @override
  Widget build(BuildContext context) {
    final plugins = ref.watch(installedPluginsProvider).where((p) => p.enabled &&
        (widget.providerId == null || p.manifest.packageName == widget.providerId)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.providerId == null ? 'Search' :
          plugins.isEmpty ? 'Provider search' : 'Search ${plugins.first.manifest.name}')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _run(),
            decoration: InputDecoration(
              hintText: 'Search movies, series, anime…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: _run),
            ),
          ),
        ),
        if (_searching) const LinearProgressIndicator(minHeight: 2),
        Expanded(child: plugins.isEmpty
            ? const Center(child: Text('No enabled provider available. Install or enable one in Extensions.'))
            : _query.isEmpty
                ? Center(child: Text(widget.providerId == null
                    ? 'Type to search across all plugins.' : 'Type to search this provider.'))
                : ListView(children: [
                    for (final plugin in plugins)
                      if (_results.containsKey(plugin.manifest.packageName) || _errors.containsKey(plugin.manifest.packageName)) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                          child: Text(plugin.manifest.name, style: Theme.of(context).textTheme.titleMedium),
                        ),
                        if (_errors.containsKey(plugin.manifest.packageName))
                          ListTile(title: const Text('Search failed'), subtitle: Text(_errors[plugin.manifest.packageName]!))
                        else if (_results[plugin.manifest.packageName]!.isEmpty)
                          const ListTile(title: Text('No results'), subtitle: Text('Try another query.'))
                        else
                          for (final item in _results[plugin.manifest.packageName]!)
                            ListTile(
                              leading: item.posterUrl.isEmpty ? const Icon(Icons.movie) :
                                CachedNetworkImage(imageUrl: item.posterUrl, width: 45, fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => const Icon(Icons.movie)),
                              title: Text(item.title),
                              onTap: () => context.push('/details/${Uri.encodeComponent(item.url)}?provider=${Uri.encodeComponent(plugin.manifest.packageName)}'),
                            ),
                      ],
                  ])),
      ]),
    );
  }
}

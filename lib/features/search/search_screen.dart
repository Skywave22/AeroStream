import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/plugins/plugin_engine.dart';
import '../../core/plugins/plugin_models.dart';
import '../../core/theme/aero_theme.dart';

/// Unified search across every installed plugin.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';
  bool _searching = false;
  final Map<String, List<MultimediaItem>> _results = {};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final q = _controller.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _query = q;
      _searching = true;
      _results.clear();
    });
    final engine = ref.read(pluginEngineProvider);
    final plugins = ref.read(installedPluginsProvider).where((p) => p.enabled);
    for (final plugin in plugins) {
      try {
        final items = await engine.search(plugin, q);
        if (!mounted) return;
        setState(() => _results[plugin.manifest.name] = items);
      } catch (_) {
        // Keep going — one broken plugin must not kill the search.
      }
    }
    if (mounted) setState(() => _searching = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _run(),
              decoration: InputDecoration(
                hintText: 'Search movies, series, anime…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded),
                  onPressed: _run,
                ),
              ),
            ),
          ),
          if (_searching) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _query.isEmpty
                ? const Center(child: Text('Type to search across all plugins.'))
                : ListView(
                    children: [
                      for (final entry in _results.entries) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                          child: Text(entry.key,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        if (entry.value.isEmpty)
                          const ListTile(title: Text('No results'), subtitle: Text('Try another query.')),
                        SizedBox(
                          height: 190,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            itemCount: entry.value.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 12),
                            itemBuilder: (_, i) {
                              final item = entry.value[i];
                              return GestureDetector(
                                onTap: () => context.push('/details/${Uri.encodeComponent(item.url)}'),
                                child: SizedBox(
                                  width: 110,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(AeroRadius.md),
                                        child: AspectRatio(
                                          aspectRatio: 2 / 3,
                                          child: CachedNetworkImage(
                                            imageUrl: item.posterUrl,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, __, ___) =>
                                                const ColoredBox(color: AeroColors.surfaceAlt),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

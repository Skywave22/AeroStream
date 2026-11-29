import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/plugins/plugin_engine.dart';
import '../../core/plugins/plugin_models.dart';
import '../../core/theme/aero_theme.dart';

/// Home: hero carousel ("Trending") + poster rails per plugin category.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plugins = ref.watch(installedPluginsProvider);
    final enabled = plugins.where((p) => p.enabled).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('AeroStream', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
        actions: [
          IconButton(
            icon: const Icon(Icons.extension_rounded),
            tooltip: 'Extensions',
            onPressed: () => context.push('/extensions'),
          ),
        ],
      ),
      body: enabled.isEmpty
          ? const _EmptyHome()
          : ListView.builder(
              itemCount: enabled.length,
              itemBuilder: (_, i) => _PluginRails(plugin: enabled[i]),
            ),
    );
  }
}

class _EmptyHome extends StatelessWidget {
  const _EmptyHome();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.extension_off_rounded, size: 72, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text('No plugins installed', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Add a repository in Extensions to start watching. AeroStream ships with no content of its own.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => context.push('/extensions'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add repository'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PluginRails extends ConsumerWidget {
  const _PluginRails({required this.plugin});
  final InstalledPlugin plugin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(pluginEngineProvider);
    return FutureBuilder<Map<String, List<MultimediaItem>>>(
      future: engine.getHome(plugin),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final data = snap.data ?? {};
        if (data.isEmpty) {
          return ListTile(
            leading: const Icon(Icons.cloud_off_rounded),
            title: Text(plugin.manifest.name),
            subtitle: Text(snap.error?.toString() ?? 'No content returned'),
          );
        }
        final trending = data['Trending'] ?? data.values.first;
        final categories = data.keys.where((k) => k != 'Trending').toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _HeroCarousel(items: trending),
            for (final cat in categories) _PosterRail(title: cat, items: data[cat]!),
          ],
        );
      },
    );
  }
}

class _HeroCarousel extends StatelessWidget {
  const _HeroCarousel({required this.items});
  final List<MultimediaItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 300,
      child: PageView.builder(
        itemCount: items.length,
        itemBuilder: (_, i) {
          final item = items[i];
          return GestureDetector(
            onTap: () => context.push('/details/${Uri.encodeComponent(item.url)}'),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CachedNetworkImage(
                  imageUrl: item.bannerUrl.isNotEmpty ? item.bannerUrl : item.posterUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => const ColoredBox(color: AeroColors.surfaceAlt),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(gradient: AeroTheme.heroGradient(scheme)),
                ),
                Positioned(
                  left: 20, right: 20, bottom: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Row(children: [
                        if (item.score > 0) ...[
                          const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                          const SizedBox(width: 4),
                          Text(item.score.toStringAsFixed(1),
                              style: const TextStyle(color: Colors.white)),
                          const SizedBox(width: 12),
                        ],
                        if (item.year > 0) Text('${item.year}', style: const TextStyle(color: Colors.white70)),
                        const SizedBox(width: 12),
                        Chip(
                          label: Text(item.type.toUpperCase(), style: const TextStyle(fontSize: 10)),
                          visualDensity: VisualDensity.compact,
                        ),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PosterRail extends StatelessWidget {
  const _PosterRail({required this.title, required this.items});
  final String title;
  final List<MultimediaItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _PosterCard(item: items[i]),
          ),
        ),
      ],
    );
  }
}

class _PosterCard extends StatelessWidget {
  const _PosterCard({required this.item});
  final MultimediaItem item;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/details/${Uri.encodeComponent(item.url)}'),
      child: SizedBox(
        width: 120,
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
                  placeholder: (_, __) => const ColoredBox(color: AeroColors.surfaceAlt),
                  errorWidget: (_, __, ___) => const ColoredBox(color: AeroColors.surfaceAlt),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            if (item.score > 0)
              Row(children: [
                const Icon(Icons.star_rounded, size: 12, color: Colors.amber),
                const SizedBox(width: 3),
                Text(item.score.toStringAsFixed(1), style: const TextStyle(fontSize: 11, color: AeroColors.textDim)),
              ]),
          ],
        ),
      ),
    );
  }
}

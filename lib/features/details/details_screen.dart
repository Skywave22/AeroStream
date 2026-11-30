import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/plugins/plugin_engine.dart';
import '../../core/plugins/plugin_models.dart';
import '../../core/theme/aero_theme.dart';

/// Details: backdrop, metadata, episodes, and source resolution.
class DetailsScreen extends ConsumerWidget {
  const DetailsScreen({super.key, required this.url, this.providerId});
  final String url;
  final String? providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plugins = ref.watch(installedPluginsProvider).where((p) => p.enabled && (providerId == null || p.manifest.packageName == providerId)).toList();
    return Scaffold(
      body: plugins.isEmpty
          ? const Center(child: Text('The provider is not available. Install or enable it in Extensions.'))
          : FutureBuilder<MultimediaItem?>(
              future: _loadFirst(ref, plugins, url),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final item = snap.data;
                if (item == null) {
                  return Center(
                    child: Text('Could not load details.\n${snap.error ?? ''}', textAlign: TextAlign.center),
                  );
                }
                return _DetailsBody(item: item, plugins: plugins);
              },
            ),
    );
  }

  Future<MultimediaItem?> _loadFirst(WidgetRef ref, List<InstalledPlugin> plugins, String url) async {
    final engine = ref.read(pluginEngineProvider);
    for (final plugin in plugins) {
      try {
        final item = await engine.load(plugin, url);
        if (item != null) return item.copyWithProvider(plugin.manifest.name);
      } catch (e) {
        if (plugins.length == 1) rethrow;
      }
    }
    return null;
  }
}

class _DetailsBody extends ConsumerStatefulWidget {
  const _DetailsBody({required this.item, required this.plugins});
  final MultimediaItem item;
  final List<InstalledPlugin> plugins;
  @override
  ConsumerState<_DetailsBody> createState() => _DetailsBodyState();
}

class _DetailsBodyState extends ConsumerState<_DetailsBody> {
  List<StreamResult> _streams = const [];
  bool _resolving = false;
  String? _error;

  Future<void> _resolve(String targetUrl) async {
    setState(() {
      _resolving = true;
      _error = null;
      _streams = const [];
    });
    final engine = ref.read(pluginEngineProvider);
    for (final plugin in widget.plugins) {
      try {
        final streams = await engine.loadStreams(plugin, targetUrl);
        if (streams.isNotEmpty) {
          if (mounted) {
            setState(() {
              _streams = streams;
              _resolving = false;
            });
          }
          return;
        }
      } catch (e) {
        _error = e.toString();
      }
    }
    if (mounted) {
      setState(() {
        _resolving = false;
        _streams = const [];
        _error ??= 'No playable sources returned by this provider.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final scheme = Theme.of(context).colorScheme;
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 320,
          pinned: true,
          backgroundColor: AeroColors.ink,
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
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
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (item.year > 0) Chip(label: Text('${item.year}')),
                  if (item.score > 0)
                    Chip(
                      avatar: const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                      label: Text(item.score.toStringAsFixed(1)),
                    ),
                  if (item.contentRating.isNotEmpty) Chip(label: Text(item.contentRating)),
                  Chip(label: Text(item.type.toUpperCase())),
                  if (item.provider.isNotEmpty) Chip(label: Text(item.provider)),
                ]),
                if (item.description.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(item.description, style: const TextStyle(color: AeroColors.textDim, height: 1.5)),
                ],
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _resolving ? null : () => _resolve(item.url),
                  icon: _resolving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.play_arrow_rounded),
                  label: const Text('Watch'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: TextStyle(color: scheme.error)),
                ],
                if (_streams.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Sources', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final s in _streams)
                    ListTile(
                      leading: const Icon(Icons.play_circle_outline_rounded),
                      title: Text(s.source),
                      subtitle: Text(s.quality.isEmpty ? 'Auto' : s.quality),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        if (s.url.startsWith('magnet:') || s.url.toLowerCase().contains('.torrent')) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Torrent and magnet sources are not supported by the built-in players.')));
                          return;
                        }
                        context.push(
                        '/player?url=${Uri.encodeComponent(s.url)}&title=${Uri.encodeComponent(item.title)}&headers=${Uri.encodeComponent(jsonEncode(s.headers))}',
                      );
                      },
                    ),
                ],
                if (item.episodes.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text('Episodes', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final ep in item.episodes)
                    ListTile(
                      leading: CircleAvatar(child: Text('${ep.episode}')),
                      title: Text(ep.name),
                      subtitle: Text([
                        if (ep.season > 0) 'S${ep.season}',
                        if (ep.runtime > 0) '${ep.runtime} min',
                        if (ep.airDate.isNotEmpty) ep.airDate,
                      ].join(' · ')),
                      trailing: const Icon(Icons.play_arrow_rounded),
                      onTap: () => _resolve(ep.url),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

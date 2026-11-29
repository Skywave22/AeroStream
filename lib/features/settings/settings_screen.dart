import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/storage/settings_store.dart';

/// Settings — including the player-engine switch (VLC default / MPV).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(playerEngineProvider);
    final store = ref.watch(settingsStoreProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const ListTile(
            leading: Icon(Icons.play_circle_rounded),
            title: Text('Playback', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.movie_rounded),
            title: const Text('Player engine'),
            subtitle: Text(engine.label),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _pickEngine(context, ref, engine),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.history_rounded),
            title: const Text('Resume playback'),
            subtitle: const Text('Continue where you left off'),
            value: store.resumePlayback,
            onChanged: (v) async {
              await store.setResumePlayback(v);
              ref.invalidate(settingsStoreProvider);
            },
          ),
          ListTile(
            leading: const Icon(Icons.high_quality_rounded),
            title: const Text('Preferred quality'),
            subtitle: Text(store.preferredQuality),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () async {
              final v = await showDialog<String>(
                context: context,
                builder: (_) => SimpleDialog(
                  title: const Text('Preferred quality'),
                  children: [
                    for (final q in ['Auto', '2160p', '1440p', '1080p', '720p', '480p', '360p'])
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, q),
                        child: Text(q),
                      ),
                  ],
                ),
              );
              if (v != null) {
                await store.setPreferredQuality(v);
                ref.invalidate(settingsStoreProvider);
              }
            },
          ),
          const Divider(height: 32),
          const ListTile(
            leading: Icon(Icons.extension_rounded),
            title: Text('Extensions', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.extension_rounded),
            title: const Text('Manage plugins & repositories'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/extensions'),
          ),
          const Divider(height: 32),
          const ListTile(
            leading: Icon(Icons.info_rounded),
            title: Text('About AeroStream'),
            subtitle: Text('Flutter + Rust · libvlc / libmpv · GPL-3.0'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickEngine(BuildContext context, WidgetRef ref, PlayerEngineKind current) async {
    final picked = await showDialog<PlayerEngineKind>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Player engine'),
        children: [
          for (final kind in PlayerEngineKind.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, kind),
              child: Row(children: [
                Icon(kind == PlayerEngineKind.vlc ? Icons.traffic_rounded : Icons.play_circle_outline_rounded),
                const SizedBox(width: 12),
                Expanded(child: Text(kind.label)),
                if (kind == current) const Icon(Icons.check_rounded),
              ]),
            ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'VLC (libvlc) is the default engine. MPV (libmpv) is an alternative — the change applies to the next playback.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
    if (picked != null) {
      final store = ref.read(settingsStoreProvider);
      await store.setPlayerEngine(picked);
      ref.read(playerEngineProvider.notifier).state = picked;
    }
  }
}

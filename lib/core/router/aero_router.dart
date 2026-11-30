import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/details/details_screen.dart';
import '../../features/extensions/extensions_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/player/player_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/settings/settings_screen.dart';

/// Shell navigation: Home · Search · Library · Settings.
final aeroRouter = GoRouter(
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: navigationShell.goBranch,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
            NavigationDestination(icon: Icon(Icons.video_library_rounded), label: 'Library'),
            NavigationDestination(icon: Icon(Icons.settings_rounded), label: 'Settings'),
          ],
        ),
      ),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/search', builder: (_, __) => const SearchScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/library', builder: (_, __) => const LibraryScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
        ]),
      ],
    ),
    GoRoute(
      path: '/details/:url',
      builder: (_, state) => DetailsScreen(url: state.pathParameters['url']!, providerId: state.uri.queryParameters['provider']),
    ),
    GoRoute(path: '/provider-search', builder: (_, state) => SearchScreen(providerId: state.uri.queryParameters['provider'])),
    GoRoute(
      path: '/player',
      builder: (_, state) => PlayerScreen(
        url: state.uri.queryParameters['url'] ?? '',
        title: state.uri.queryParameters['title'] ?? '',
        headers: state.uri.queryParameters['headers'],
      ),
    ),
    GoRoute(path: '/extensions', builder: (_, __) => const ExtensionsScreen()),
  ],
);

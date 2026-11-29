# AeroStream — Architecture & Build Plan

## 1. Vision

AeroStream is a premium, human-made streaming client in the spirit of
SkyStream/CloudStream: **no bundled content**, everything comes from
user-installed extensions. Two internal players (libvlc default, libmpv),
a Rust core, and a polished Material 3 UI across every platform.

## 2. Stack

| Layer | Technology |
|---|---|
| UI | Flutter + Dart, Riverpod, go_router, Hive |
| Theme | Material 3, dynamic_color, Outfit typeface, glass/gradient surfaces |
| Core | Rust crate `aerostream_core` via flutter_rust_bridge |
| JS runtime | QuickJS (`rquickjs`) — SkyStream Gen-2 compatible |
| Players | `vlc_player` (libvlc, default) + `media_kit` (libmpv) |
| Build | GitHub Actions matrix (Android, TV, iOS, Windows, macOS, Linux) |

## 3. Rust core (`rust/`)

- `plugin_engine` — QuickJS host exposing the Gen-2 bridge:
  `http_get`, `http_post`, `http_parallel`, `parse_html`, `crypto.decryptAES`,
  `getAndUnpack`, `solveCaptcha` (stub → UI sheet), timers, `btoa`/`atob`,
  classes `MultimediaItem`, `Episode`, `StreamResult`, `Actor`, `Trailer`,
  `NextAiring`, global `manifest`.
- `http` — reqwest client with browser UA, redirects, timeouts.
- `html` — scraper DOM helpers (scraper crate).
- `crypto` — AES-CBC/GCM decrypt + PBKDF2.
- `m3u8` — master/variant parsing for quality lists.
- `models` — serde schemas shared with Dart.

## 4. Plugin system (SkyStream-compatible)

- Package: `.sky` = zip(`plugin.json`, `plugin.js`).
- Repository: `repo.json` → `pluginLists[]` → `plugins.json` → `.sky` URLs.
- Contract: `getHome(cb)`, `search(query, cb)`, `load(url, cb)`,
  `loadStreams(url, cb)` → `{ success, data }`.
- `plugin.json`: `packageName`, `name`, `version`, `baseUrl`, `domains[]`
  (mirror selector), `providers[]` (sub-feeds, static or dynamic via
  `manifest.providerId`).
- Dashboard rule: category `"Trending"` → hero carousel; others → rails.
- Extractors: bundled JS extractor registry (MixDrop, StreamTape, Voe,
  Filemoon, DoodStream, …) resolved inside `loadStreams`.

## 5. Players

One `AeroPlayer` interface, two engines:

- **VLC engine** (`VlcEngine`) — default. libvlc via `vlc_player`.
- **MPV engine** (`MpvEngine`) — libmpv via `media_kit`.
- Shared chrome: play/pause, seek, speed, quality (HLS variants), audio /
  subtitle tracks, episodes, sources, PiP, resume, skip segments.
- Settings → Playback → Player engine: VLC / MPV (applies on next playback).

## 6. App structure

```
lib/
  main.dart
  app.dart                  # MaterialApp.router + theme
  core/
    theme/                  # AeroTheme, AeroColors, AeroText
    router/                 # go_router shell (Home/Search/Library/Settings)
    storage/                # Hive boxes + settings
    network/                # Dio client (UA, DoH-ready)
    plugins/                # models, engine bridge, repository, providers
    player/                 # AeroPlayer, VlcEngine, MpvEngine, chrome UI
  features/
    home/  search/  details/  library/  settings/  extensions/
rust/
  aerostream_core/          # plugin_engine, http, html, crypto, m3u8, models
```

## 7. Platforms & CI

GitHub Actions (`.github/workflows/build.yml`): matrix builds Android APK
(arm64 + armv7/TV), iOS IPA (unsigned), Windows zip, macOS dmg (arm64/x64),
Linux (deb/AppImage/tar.gz). Release workflow publishes on tags.

## 8. Roadmap

1. ✅ Foundation: repo, theme, router, Rust core, plugin models, dual-player
   abstraction, CI.
2. ✅ Plugin engine wiring (QuickJS ↔ Dart via FRB JSON-string API, stub
   bindings committed, CI codegen overwrites), repo install/update, home
   rails, Hive persistence for installed plugins, `cargo check` CI job.
3. Details + source resolution + player chrome polish.
4. Search, library, resume, subtitles, tracking (Trakt/Simkl/MAL/AniList).
5. CloudStream `.cs3` + Stremio addons + Nuvio compatibility layers.
6. Downloads, torrents, TV/D-pad navigation, 40+ locales.

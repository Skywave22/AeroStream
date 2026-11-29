# AeroStream

A modern, premium, cross-platform media streaming client — **Flutter + Dart UI, Rust core**.

Built for Android, Android TV, iOS, Windows, macOS and Linux from a single codebase.

> AeroStream ships with **no content of its own**. All media comes from the
> extensions you install. Please don't create or use extensions that host
> copyrighted media.

## Highlights

- 🎬 **Dual internal players** — **libvlc** (default) and **libmpv**, switchable
  any time in Settings → Playback. One unified player UI on top of both engines.
- 🧩 **SkyStream-compatible plugin system** — install `.sky` plugins and
  repositories (`repo.json → plugins.json → .sky`), with mirror domains,
  sub-providers, and the full Gen-2 JS bridge (`getHome` / `search` / `load` /
  `loadStreams`, `MultimediaItem`, `Episode`, `StreamResult`).
- ⚙️ **Rust core** (`aerostream_core`) — QuickJS plugin host, HTTP, HTML
  parsing, crypto and M3U8 handling in Rust, bridged to Flutter with
  flutter_rust_bridge.
- 🎨 **Premium human-made UI/UX** — Material 3, dynamic color, glass surfaces,
  hero carousel, poster rails, smooth shared-element transitions.
- 📺 **All platforms** — Android, Android TV, iOS (sideload), Windows, macOS, Linux.
- ☁️ **Built on GitHub Actions** — every push builds all platforms; releases
  publish installers/APKs automatically.

## Quick start

```bash
flutter pub get
flutter run            # or: flutter run -d windows / -d macos / -d linux
```

Rust core (used via flutter_rust_bridge):

```bash
cd rust
cargo build
```

## Plugin development

Plugins are plain JavaScript. See [`docs/PLUGIN_GUIDE.md`](docs/PLUGIN_GUIDE.md)
and the full architecture plan in [`docs/PLAN.md`](docs/PLAN.md).

## License

GPL-3.0-only. See [LICENSE](LICENSE).

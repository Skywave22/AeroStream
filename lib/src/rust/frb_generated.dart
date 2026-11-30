// Stub for the flutter_rust_bridge generated entrypoint.
//
// CI's `flutter_rust_bridge_codegen generate` replaces this file with the
// real generated bindings (which also load the native library). The stub
// keeps `RustLib.init()` callable so `main.dart` compiles and runs in
// pure-Dart contexts (tests, web) without a native library.
//
// The `init` parameter list mirrors the codegen output exactly
// (`api`/`handler`/`externalLibrary`/`forceSameCodegenVersion`) so that
// call sites — including the iOS/macOS `ExternalLibrary.process` fallback
// in main.dart — type-check against the stub as well as the real file.

class RustLib {
  static Future<void> init({
    Object? api,
    Object? handler,
    Object? externalLibrary,
    bool forceSameCodegenVersion = true,
  }) async {
    // Real generated code loads the native library here.
  }
}

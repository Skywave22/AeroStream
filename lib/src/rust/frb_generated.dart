// Stub for the flutter_rust_bridge generated entrypoint.
//
// CI's `flutter_rust_bridge_codegen generate` replaces this file with the
// real generated bindings (which also load the native library). The stub
// keeps `RustLib.init()` callable so `main.dart` compiles and runs in
// pure-Dart contexts (tests, web) without a native library.

class RustLib {
  static Future<void> init() async {
    // Real generated code loads the native library here.
  }
}

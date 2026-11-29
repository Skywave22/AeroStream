// Stub bindings for the Rust core (aerostream_core).
//
// These mirror the flutter_rust_bridge generated API 1:1 (all functions
// return JSON strings). In CI, `flutter_rust_bridge_codegen generate`
// overwrites this file with the real generated bindings — the signatures
// below are the contract the Rust side (`rust/aerostream_core/src/api.rs`)
// implements, so Dart code written against this stub keeps working.
//
// Until the native library is built and loaded, every call throws a
// [RustCoreUnavailable] error which the app surfaces gracefully.

import 'dart:ffi' as ffi;

/// Thrown when the Rust core native library is not available.
class RustCoreUnavailable implements Exception {
  RustCoreUnavailable(this.message);
  final String message;
  @override
  String toString() => 'RustCoreUnavailable: $message';
}

/// Entry point mirroring the generated `RustLib.init()`.
class RustLib {
  static Future<void> init() async {
    // Real generated code loads the native library here. The stub is a
    // no-op so pure-Dart contexts (tests, web) keep working.
  }
}

Never _unavailable(String fn) =>
    throw RustCoreUnavailable('$fn: native core not built. Run codegen + cargo build (see docs/PLAN.md).');

Future<String> coreVersion() async => _unavailable('coreVersion');
Future<String> bridgeInfo() async => _unavailable('bridgeInfo');
Future<String> fetchUrl(String url, Map<String, String> headers) async =>
    _unavailable('fetchUrl');
Future<String> parseHls(String playlistUrl, String content) async =>
    _unavailable('parseHls');
Future<String> parseRepo(String json) async => _unavailable('parseRepo');
Future<String> decryptAes(String dataB64, String keyB64, String ivB64) async =>
    _unavailable('decryptAes');
Future<String> pbkdf2Key(String password, String saltB64, int iterations, int keyLength) async =>
    _unavailable('pbkdf2Key');
Future<String> parseHtmlBridge(String html, String selector, String? attr) async =>
    _unavailable('parseHtmlBridge');
Future<String> runPluginFunction(List<int> skyBytes, String function, String? arg) async =>
    _unavailable('runPluginFunction');

// Keep the ffi import referenced so the stub compiles identically to the
// generated file's imports in analyzer output.
final _ = ffi.sizeof<ffi.Int32>();

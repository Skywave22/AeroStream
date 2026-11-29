// Stub bindings for the Rust core (aerostream_core).
//
// These mirror the flutter_rust_bridge generated API 1:1 (named parameters,
// all functions return JSON strings). In CI,
// `flutter_rust_bridge_codegen generate` overwrites this file with the real
// generated bindings — the signatures below are the contract the Rust side
// (`rust/aerostream_core/src/api.rs`) implements, so Dart code written
// against this stub keeps working under both.
//
// Until the native library is built and loaded, every call throws a
// [RustCoreUnavailable] error which the app surfaces gracefully.

import 'dart:typed_data';

/// Thrown when the Rust core native library is not available.
class RustCoreUnavailable implements Exception {
  RustCoreUnavailable(this.message);
  final String message;
  @override
  String toString() => 'RustCoreUnavailable: $message';
}

Never _unavailable(String fn) =>
    throw RustCoreUnavailable('$fn: native core not built. Run codegen + cargo build (see docs/PLAN.md).');

Future<String> coreVersion() async => _unavailable('coreVersion');
Future<String> bridgeInfo() async => _unavailable('bridgeInfo');
Future<String> fetchUrl({required String url, required Map<String, String> headers}) async =>
    _unavailable('fetchUrl');
Future<String> parseHls({required String playlistUrl, required String content}) async =>
    _unavailable('parseHls');
Future<String> parseRepo({required String json}) async => _unavailable('parseRepo');
Future<String> decryptAes({required String dataB64, required String keyB64, required String ivB64}) async =>
    _unavailable('decryptAes');
Future<String> pbkdf2Key(
        {required String password, required String saltB64, required int iterations, required int keyLength}) async =>
    _unavailable('pbkdf2Key');
Future<String> parseHtmlBridge({required String html, required String selector, String? attr}) async =>
    _unavailable('parseHtmlBridge');
Future<String> runPluginFunction({required Uint8List skyBytes, required String function, String? arg}) async =>
    _unavailable('runPluginFunction');

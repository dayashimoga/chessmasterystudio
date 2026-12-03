import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import 'engine_models.dart';
import 'engine_service.dart';

typedef _FreeCStringNative = Void Function(Pointer<Char> ptr);
typedef _FreeCStringDart = void Function(Pointer<Char> ptr);

typedef _EngineConnectNative = Pointer<Char> Function(
  Pointer<Uint8> ptr,
  Size len,
);
typedef _EngineConnectDart = Pointer<Char> Function(
  Pointer<Uint8> ptr,
  int len,
);

typedef _EngineSearchNative = Pointer<Char> Function(
  Uint64 engineId,
  Pointer<Uint8> ptr,
  Size len,
);
typedef _EngineSearchDart = Pointer<Char> Function(
  int engineId,
  Pointer<Uint8> ptr,
  int len,
);

typedef _EngineCancelNative = Pointer<Char> Function(
  Uint64 engineId,
  Uint64 epoch,
);
typedef _EngineCancelDart = Pointer<Char> Function(int engineId, int epoch);

typedef _EngineIdOnlyNative = Pointer<Char> Function(Uint64 engineId);
typedef _EngineIdOnlyDart = Pointer<Char> Function(int engineId);

class NativeEngineService implements EngineService, EngineDiagnosticsProvider {
  NativeEngineService({String? nativeLibraryPath})
      : _libraryPath = nativeLibraryPath;

  final String? _libraryPath;
  DynamicLibrary? _lib;

  late final _FreeCStringDart _freeCString;
  late final _EngineConnectDart _connect;
  late final _EngineConnectDart _discover;
  late final _EngineSearchDart _search;
  late final _EngineCancelDart _cancelEpoch;
  late final _EngineIdOnlyDart _poll;
  late final _EngineIdOnlyDart _destroy;

  void _ensureLoaded() {
    if (_lib != null) return;
    final DynamicLibrary lib = _openLibrary(_libraryPath);
    _lib = lib;
    _freeCString = lib.lookupFunction<_FreeCStringNative, _FreeCStringDart>(
      'studio_ffi_free_cstring',
    );
    _connect = lib.lookupFunction<_EngineConnectNative, _EngineConnectDart>(
      'studio_ffi_engine_connect',
    );
    _discover = lib.lookupFunction<_EngineConnectNative, _EngineConnectDart>(
      'studio_ffi_engine_discover',
    );
    _search = lib.lookupFunction<_EngineSearchNative, _EngineSearchDart>(
      'studio_ffi_engine_search',
    );
    _cancelEpoch = lib.lookupFunction<_EngineCancelNative, _EngineCancelDart>(
      'studio_ffi_engine_cancel_epoch',
    );
    _poll = lib.lookupFunction<_EngineIdOnlyNative, _EngineIdOnlyDart>(
      'studio_ffi_engine_poll',
    );
    _destroy = lib.lookupFunction<_EngineIdOnlyNative, _EngineIdOnlyDart>(
      'studio_ffi_engine_destroy',
    );
  }

  DynamicLibrary _openLibrary(String? explicitPath) {
    if (Platform.isIOS) {
      return DynamicLibrary.process();
    }
    final String exeDir = File(Platform.resolvedExecutable).parent.path;
    final List<String> candidates = <String>[
      if (explicitPath != null && explicitPath.isNotEmpty) explicitPath,
      if (Platform.isWindows) ...<String>[
        '$exeDir${Platform.pathSeparator}studio_ffi.dll',
        'studio_ffi.dll',
        '../target/release/studio_ffi.dll',
        '../target/debug/studio_ffi.dll',
        'target/release/studio_ffi.dll',
        'target/debug/studio_ffi.dll',
      ] else if (Platform.isMacOS) ...<String>[
        '$exeDir${Platform.pathSeparator}libstudio_ffi.dylib',
        '$exeDir/../Frameworks/libstudio_ffi.dylib',
        'libstudio_ffi.dylib',
        '../target/release/libstudio_ffi.dylib',
        '../target/debug/libstudio_ffi.dylib',
      ] else ...<String>[
        '$exeDir${Platform.pathSeparator}libstudio_ffi.so',
        '$exeDir/lib/libstudio_ffi.so',
        'libstudio_ffi.so',
        '../target/release/libstudio_ffi.so',
        '../target/debug/libstudio_ffi.so',
      ],
    ];

    for (final String path in candidates) {
      if (path.contains('/') || path.contains('\\')) {
        if (!File(path).existsSync()) continue;
      }
      try {
        return DynamicLibrary.open(path);
      } catch (_) {}
    }

    throw const BridgeException(
      code: 'LibraryLoadError',
      message: 'Could not load studio_ffi dynamic library.',
    );
  }

  String _consumeCString(Pointer<Char> ptr) {
    if (ptr == nullptr) {
      throw const BridgeException(
        code: 'NullFfiPointer',
        message: 'Native library returned null pointer.',
      );
    }
    try {
      final Pointer<Uint8> bytesPtr = ptr.cast<Uint8>();
      var len = 0;
      while (bytesPtr[len] != 0) {
        len++;
      }
      return utf8.decode(bytesPtr.asTypedList(len));
    } finally {
      _freeCString(ptr);
    }
  }

  T _withUtf8<T>(String input, T Function(Pointer<Uint8> ptr, int len) fn) {
    final Uint8List bytes = Uint8List.fromList(utf8.encode(input));
    if (bytes.isEmpty) {
      return fn(nullptr, 0);
    }
    final Pointer<Uint8> ptr = _malloc(bytes.length);
    ptr.asTypedList(bytes.length).setAll(0, bytes);
    try {
      return fn(ptr, bytes.length);
    } finally {
      _freeNative(ptr);
    }
  }

  static final _MallocFn _malloc = _resolveMalloc();
  static final _FreeFn _freeNative = _resolveFree();

  static _MallocFn _resolveMalloc() {
    final DynamicLibrary stdlib = Platform.isWindows
        ? DynamicLibrary.open('msvcrt.dll')
        : DynamicLibrary.process();
    return stdlib.lookupFunction<
        Pointer<Uint8> Function(IntPtr),
        Pointer<Uint8> Function(int)>('malloc');
  }

  static _FreeFn _resolveFree() {
    final DynamicLibrary stdlib = Platform.isWindows
        ? DynamicLibrary.open('msvcrt.dll')
        : DynamicLibrary.process();
    return stdlib.lookupFunction<
        Void Function(Pointer<Uint8>),
        void Function(Pointer<Uint8>)>('free');
  }

  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    _ensureLoaded();
    final String payload = jsonEncode(<String, dynamic>{
      'binary_path': binaryPath,
      'candidates': candidates,
      'options': options.toJson(),
    });
    final String raw = _withUtf8(
      payload,
      (Pointer<Uint8> p, int l) => _consumeCString(_connect(p, l)),
    );
    return decodeBridgeEnvelope(raw, (dynamic data) {
      final Map<String, dynamic> map = data as Map<String, dynamic>;
      return EngineConnectionResult(
        engineId: map['engine_id'] as int,
        status: EngineStatusReportDto.fromJson(
          map['status'] as Map<String, dynamic>,
        ),
      );
    });
  }

  @override
  Future<void> requestSearch({
    required int engineId,
    required int sessionId,
    required int stateEpoch,
    required String fen,
    int multipv = 1,
    SearchLimitDto limit = const DepthLimitDto(14),
    bool analyseMode = true,
  }) async {
    _ensureLoaded();
    final String payload = jsonEncode(<String, dynamic>{
      'session_id': sessionId,
      'state_epoch': stateEpoch,
      'fen': fen,
      'multipv': multipv,
      'limit': limit.toJson(),
      'analyse_mode': analyseMode,
    });
    final String raw = _withUtf8(
      payload,
      (Pointer<Uint8> p, int l) => _consumeCString(_search(engineId, p, l)),
    );
    decodeBridgeEnvelope<bool>(raw, (dynamic d) => d as bool);
  }

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {
    _ensureLoaded();
    final String raw = _consumeCString(_cancelEpoch(engineId, currentEpoch));
    decodeBridgeEnvelope<bool>(raw, (dynamic d) => d as bool);
  }

  @override
  Future<EnginePollResult> poll(int engineId) async {
    _ensureLoaded();
    final String raw = _consumeCString(_poll(engineId));
    return decodeBridgeEnvelope(raw, (dynamic data) {
      final Map<String, dynamic> map = data as Map<String, dynamic>;
      return EnginePollResult(
        status: EngineStatusReportDto.fromJson(
          map['status'] as Map<String, dynamic>,
        ),
        evaluations: (map['evaluations'] as List<dynamic>)
            .map(
              (dynamic e) =>
                  EngineEvaluationDto.fromJson(e as Map<String, dynamic>),
            )
            .toList(growable: false),
      );
    });
  }

  @override
  Future<void> disconnect(int engineId) async {
    _ensureLoaded();
    final String raw = _consumeCString(_destroy(engineId));
    decodeBridgeEnvelope<bool>(raw, (dynamic d) => d as bool);
  }

  @override
  Future<EngineDiscoveryReportDto> discoverDiagnostics({
    String? binaryPath,
    List<String> candidates = const <String>[],
  }) async {
    _ensureLoaded();
    final String payload = jsonEncode(<String, dynamic>{
      'binary_path': binaryPath,
      'candidates': candidates,
    });
    final String raw = _withUtf8(
      payload,
      (Pointer<Uint8> p, int l) => _consumeCString(_discover(p, l)),
    );
    return decodeBridgeEnvelope(raw, (dynamic data) {
      return EngineDiscoveryReportDto.fromJson(data as Map<String, dynamic>);
    });
  }
}

typedef _MallocFn = Pointer<Uint8> Function(int size);
typedef _FreeFn = void Function(Pointer<Uint8> ptr);

EngineService createPlatformEngineService({String? nativeLibraryPath}) {
  return NativeEngineService(nativeLibraryPath: nativeLibraryPath);
}

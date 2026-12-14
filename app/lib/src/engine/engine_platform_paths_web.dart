Future<List<String>> discoverCandidatePaths() async =>
    const <String>['stockfish_worker.js'];

Future<bool> ensureExecutable(String path) async => false;

Future<List<String>> supportedAbis() async => const <String>['wasm32'];

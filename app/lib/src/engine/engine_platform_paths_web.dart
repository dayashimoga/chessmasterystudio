Future<List<String>> discoverCandidatePaths() async => const <String>[
  'stockfish/stockfish-19-lite.js',
  'stockfish/stockfish-19-lite-single.js',
  'stockfish_worker.js',
];

Future<bool> ensureExecutable(String path) async => false;

Future<List<String>> supportedAbis() async => const <String>['wasm32'];

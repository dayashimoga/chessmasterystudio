import 'dart:io';

import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:flutter_test/flutter_test.dart';

String _resolveNativeLibraryPath() {
  final candidates = <String>[
    if (Platform.isWindows) ...[
      '../target/release/studio_ffi.dll',
      '../target/debug/studio_ffi.dll',
      'target/release/studio_ffi.dll',
      'target/debug/studio_ffi.dll',
    ] else if (Platform.isMacOS) ...[
      '../target/release/libstudio_ffi.dylib',
      '../target/debug/libstudio_ffi.dylib',
    ] else ...[
      '../target/release/libstudio_ffi.so',
      '../target/debug/libstudio_ffi.so',
    ],
  ];

  for (final path in candidates) {
    if (File(path).existsSync()) {
      return path;
    }
  }
  throw StateError(
    'Compiled studio_ffi shared library not found. Run `cargo build --release -p studio_ffi`.',
  );
}

void main() {
  late StudioBridge bridge;
  late GameSessionController controller;

  setUp(() async {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
    controller = GameSessionController(bridge: bridge);
    await controller.initialize();
  });

  tearDown(() {
    controller.dispose();
  });

  test('live Rust FFI initializes starting position and legal moves', () {
    expect(controller.isInitialized, isTrue);
    expect(controller.snapshot!.epoch, 0);
    expect(controller.snapshot!.sideToMove, ChessColorDto.white);
    expect(controller.snapshot!.pieces.length, 32);
    expect(controller.legalMoves.length, 20);

    final e2Moves = controller.legalMovesFrom('e2');
    expect(e2Moves.map((m) => m.to).toSet(), {'e3', 'e4'});
  });

  test('applyMove commits exact PieceDelta and rejects stale epochs', () async {
    final t1 = await controller.submitMove('e2', 'e4');
    expect(t1.epoch, 1);
    expect(t1.san, 'e4');
    expect(t1.uci, 'e2e4');
    expect(t1.deltas.length, 1);
    final moved = t1.deltas.first as MovedDeltaDto;
    expect(moved.from, 'e2');
    expect(moved.to, 'e4');

    // Stale expectedEpoch=0 MUST be rejected by Rust without mutating snapshot
    await expectLater(
      () => controller.applyMoveWithEpoch(
        expectedEpoch: 0,
        from: 'e7',
        to: 'e5',
      ),
      throwsA(
        isA<BridgeException>().having((e) => e.code, 'code', 'StaleEpoch'),
      ),
    );
    expect(controller.snapshot!.epoch, 1);
    expect(controller.snapshot!.sideToMove, ChessColorDto.black);

    // Illegal move rejected without mutating snapshot
    await expectLater(
      () => controller.submitMove('e7', 'e4'),
      throwsA(
        isA<BridgeException>().having((e) => e.code, 'code', 'IllegalMove'),
      ),
    );
    expect(controller.snapshot!.epoch, 1);
  });

  test('isolated preview layer never mutates authoritative session', () async {
    await controller.submitMove('e2', 'e4');
    final authFenBefore = controller.snapshot!.fen;
    final authEpochBefore = controller.snapshot!.epoch;

    final preview = await controller.enterPreview(const [
      PreviewMoveIntentDto(from: 'e7', to: 'e5'),
      PreviewMoveIntentDto(from: 'g1', to: 'f3'),
      PreviewMoveIntentDto(from: 'b8', to: 'c6'),
    ]);

    expect(preview.isActive, isTrue);
    expect(preview.transitions.length, 3);
    expect(preview.transitions[0].san, 'e5');
    expect(preview.transitions[1].san, 'Nf3');
    expect(preview.transitions[2].san, 'Nc6');
    expect(preview.activeSnapshot!.sideToMove, ChessColorDto.white);

    // Authoritative session remains completely untouched
    expect(controller.snapshot!.fen, authFenBefore);
    expect(controller.snapshot!.epoch, authEpochBefore);

    // Submitting a real move while preview is active is blocked by coordinator
    await expectLater(
      () => controller.submitMove('e7', 'e5'),
      throwsA(
        isA<BridgeException>().having((e) => e.code, 'code', 'PreviewActive'),
      ),
    );

    controller.exitPreview();
    expect(controller.preview.isActive, isFalse);
    expect(controller.preview.activeSnapshot, isNull);
  });

  test('undo, redo, jumpToNode, castling deltas, and PGN import work end-to-end',
      () async {
    // Castling position
    await controller.initialize(fen: '4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1');
    final castle = await controller.submitMove('e1', 'g1');
    expect(castle.san, 'O-O');
    expect(castle.deltas.whereType<MovedDeltaDto>().length, 1);
    expect(castle.deltas.whereType<CastlingRookMovedDeltaDto>().length, 1);

    final undone = await controller.undo();
    expect(undone.epoch, 2);
    expect(controller.snapshot!.castlingRights, 'KQ');

    final redone = await controller.redo();
    expect(redone.epoch, 3);
    expect(redone.san, 'O-O');

    // Jump back to root node 0
    final rootSnap = await controller.jumpToNode(0);
    expect(rootSnap.epoch, 4);
    expect(rootSnap.castlingRights, 'KQ');

    // PGN load via Rust parser
    final pgn = await controller.loadPgn(
      '1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0',
    );
    expect(pgn.result, '1-0');
    expect(pgn.mainlineSan, ['e4', 'e5', 'Qh5', 'Nc6', 'Bc4', 'Nf6', 'Qxf7#']);
    expect(controller.pgnMainlineSan, pgn.mainlineSan);
  });

  test('edge cases: uninitialized errors, stale epoch guards, preview stepping, and dispose safety',
      () async {
    final fresh = GameSessionController(bridge: bridge);
    expect(fresh.lastError, isNull);
    expect(
      () => fresh.submitMove('e2', 'e4'),
      throwsA(
        isA<BridgeException>()
            .having((e) => e.code, 'code', 'UninitializedSession'),
      ),
    );
    fresh.dispose();

    // Multi-step preview stepping & undoPreviewStep (both non-empty and empty)
    await controller.stepPreviewMove('e2', 'e4');
    await controller.stepPreviewMove('e7', 'e5');
    expect(controller.preview.intents.length, 2);
    await controller.undoPreviewStep();
    expect(controller.preview.intents.length, 1);
    await controller.undoPreviewStep();
    expect(controller.preview.intents, isEmpty);
    await controller.undoPreviewStep();
    expect(controller.preview.intents, isEmpty);
    controller.exitPreview();

    await controller.submitMove('e2', 'e4');
    await controller.undo();

    // Refresh variation tree directly
    final tree = await controller.refreshVariationTree();
    expect(tree.tree.nodes.length, greaterThanOrEqualTo(2));

    // Stale epochs on undo/redo/jumpToNode/promoteVariation populate lastError cleanly
    await expectLater(
      () => controller.undo(expectedEpoch: 999),
      throwsA(isA<BridgeException>().having((e) => e.code, 'code', 'StaleEpoch')),
    );
    expect(controller.lastError?.code, 'StaleEpoch');

    await expectLater(
      () => controller.redo(expectedEpoch: 999),
      throwsA(isA<BridgeException>().having((e) => e.code, 'code', 'StaleEpoch')),
    );
    expect(controller.lastError?.code, 'StaleEpoch');

    await expectLater(
      () => controller.jumpToNode(0, expectedEpoch: 999),
      throwsA(isA<BridgeException>().having((e) => e.code, 'code', 'StaleEpoch')),
    );
    expect(controller.lastError?.code, 'StaleEpoch');

    await expectLater(
      () => controller.promoteVariation(1, expectedEpoch: 999),
      throwsA(isA<BridgeException>().having((e) => e.code, 'code', 'StaleEpoch')),
    );
    expect(controller.lastError?.code, 'StaleEpoch');

    // Disposing controller cleanly ignores post-dispose async notification safely
    final ephemeral = GameSessionController(bridge: bridge);
    await ephemeral.initialize();
    final Future<CommittedTransitionDto> pending = ephemeral.submitMove('e2', 'e4');
    ephemeral.dispose();
    await pending;
  });
}

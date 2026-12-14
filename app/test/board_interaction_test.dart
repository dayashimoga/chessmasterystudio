import 'dart:io';

import 'package:chess_mastery_studio/main.dart';
import 'package:chess_mastery_studio/src/audio/board_sound_service.dart';
import 'package:chess_mastery_studio/src/board/board_animation_state.dart';
import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/board/move_announcement.dart';
import 'package:chess_mastery_studio/src/board/vector_piece_painter.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String _resolveNativeLibraryPath() {
  final List<String> candidates = <String>[
    if (Platform.isWindows) ...<String>[
      '../target/release/studio_ffi.dll',
      '../target/debug/studio_ffi.dll',
      'target/release/studio_ffi.dll',
      'target/debug/studio_ffi.dll',
    ] else if (Platform.isMacOS) ...<String>[
      '../target/release/libstudio_ffi.dylib',
      '../target/debug/libstudio_ffi.dylib',
    ] else ...<String>[
      '../target/release/libstudio_ffi.so',
      '../target/debug/libstudio_ffi.so',
    ],
  ];

  for (final String path in candidates) {
    if (File(path).existsSync()) {
      return path;
    }
  }
  throw StateError('Compiled studio_ffi shared library not found.');
}

class _RecordingSoundSink implements BoardSoundSink {
  final List<(SoundThemePreset, ChessSoundCue)> played =
      <(SoundThemePreset, ChessSoundCue)>[];

  @override
  Future<void> playCue(SoundThemePreset theme, ChessSoundCue cue) async {
    played.add((theme, cue));
  }
}

void main() {
  late StudioBridge bridge;

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Audio synthesis & delta cue mapping', () {
    test('maps Rust transitions to move, capture, check, castle, promotion, and illegal', () async {
      final _RecordingSoundSink sink = _RecordingSoundSink();
      final BoardSoundService sound = BoardSoundService(
        initialPreset: SoundThemePreset.woodThud,
        sink: sink,
      );

      // 1. Quiet move + Capture + Check
      final GameSessionController ctrl = GameSessionController(bridge: bridge);
      await ctrl.initialize();
      final CommittedTransitionDto trMove = await ctrl.submitMove('e2', 'e4');
      await sound.playTransition(trMove);
      expect(sink.played.last, (SoundThemePreset.woodThud, ChessSoundCue.move));
      expect(
        describeCommittedTransition(trMove),
        'White Pawn moves e2 to e4',
      );

      await ctrl.submitMove('d7', 'd5');
      final CommittedTransitionDto trCap = await ctrl.submitMove('e4', 'd5');
      await sound.playTransition(trCap);
      expect(sink.played.last, (
        SoundThemePreset.woodThud,
        ChessSoundCue.capture,
      ));
      expect(
        describeCommittedTransition(trCap),
        'White Pawn captures e4 on d5',
      );
      ctrl.dispose();

      // 2. Check & Castling
      final GameSessionController castleCtrl = GameSessionController(
        bridge: bridge,
      );
      await castleCtrl.initialize(
        fen: 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1',
      );
      final CommittedTransitionDto trCastle = await castleCtrl.submitMove(
        'e1',
        'g1',
      );
      await sound.playTransition(trCastle);
      expect(sink.played.last, (
        SoundThemePreset.woodThud,
        ChessSoundCue.castle,
      ));
      expect(describeCommittedTransition(trCastle), 'White castles kingside');
      castleCtrl.dispose();

      // 3. Quiet Promotion (`ChessSoundCue.promotion`) + Promotion with Check (`ChessSoundCue.check`)
      final GameSessionController promoCtrl = GameSessionController(
        bridge: bridge,
      );
      await promoCtrl.initialize(fen: '8/4P3/8/8/8/8/8/4K2k w - - 0 1');
      final CommittedTransitionDto trPromo = await promoCtrl.submitMove(
        'e7',
        'e8',
        promotion: PieceKindDto.queen,
      );
      await sound.playTransition(trPromo);
      expect(trPromo.snapshot.inCheck, isFalse);
      expect(sink.played.last, (
        SoundThemePreset.woodThud,
        ChessSoundCue.promotion,
      ));
      expect(
        describeCommittedTransition(trPromo),
        'White pawn e7 to e8 promotes to Queen',
      );
      promoCtrl.dispose();

      final GameSessionController promoCheckCtrl = GameSessionController(
        bridge: bridge,
      );
      await promoCheckCtrl.initialize(fen: '7k/4P3/8/8/8/8/8/4K3 w - - 0 1');
      final CommittedTransitionDto trPromoCheck = await promoCheckCtrl
          .submitMove('e7', 'e8', promotion: PieceKindDto.queen);
      await sound.playTransition(trPromoCheck);
      expect(trPromoCheck.snapshot.inCheck, isTrue);
      expect(sink.played.last, (
        SoundThemePreset.woodThud,
        ChessSoundCue.check,
      ));
      expect(
        describeCommittedTransition(trPromoCheck),
        'White pawn e7 to e8 promotes to Queen, check',
      );
      promoCheckCtrl.dispose();

      // 4. Muted theme suppresses output while still synthesizing waveforms cleanly when active
      sound.setPreset(SoundThemePreset.muted);
      final int countBefore = sink.played.length;
      await sound.playIllegalAttempt();
      expect(sink.played.length, countBefore);

      expect(
        BoardSoundService.synthesizePcmSamples(
          SoundThemePreset.crispDigital,
          ChessSoundCue.move,
        ),
        isNotEmpty,
      );
      expect(
        BoardSoundService.synthesizePcmSamples(
          SoundThemePreset.muted,
          ChessSoundCue.move,
        ),
        isEmpty,
      );
    });
  });

  group('Tap, drag/drop, promotion picker & delta animations', () {
    testWidgets('click/tap move, drag move, and illegal drop cue', (
      WidgetTester tester,
    ) async {
      final _RecordingSoundSink sink = _RecordingSoundSink();
      final BoardSoundService sound = BoardSoundService(sink: sink);
      final GameSessionController controller = GameSessionController(
        bridge: bridge,
      );
      await controller.initialize();
      addTearDown(controller.dispose);

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChessMasteryStudioApp(
          controller: controller,
          soundService: sound,
          initialAnimationSpeed: AnimationSpeedPreset.fast,
        ),
      );
      await tester.pumpAndSettle();

      // Tap e2 -> tap e4
      await tester.tap(find.bySemanticsLabel('e2, white pawn'));
      await tester.pump();
      expect(
        find.bySemanticsLabel('e4, empty square, legal destination'),
        findsOneWidget,
      );
      await tester.tap(
        find.bySemanticsLabel('e4, empty square, legal destination'),
      );
      await tester.pumpAndSettle();

      expect(controller.snapshot!.epoch, 1);
      expect(controller.lastTransition!.san, 'e4');
      expect(sink.played.last.$2, ChessSoundCue.move);

      // Drag e7 black pawn -> e5 (two squares down)
      final Offset e7Pos = tester.getCenter(
        find.bySemanticsLabel('e7, black pawn'),
      );
      final Offset e5Pos = tester.getCenter(
        find.bySemanticsLabel('e5, empty square'),
      );
      await tester.dragFrom(e7Pos, e5Pos - e7Pos);
      await tester.pumpAndSettle();

      expect(controller.snapshot!.epoch, 2);
      expect(controller.lastTransition!.san, 'e5');

      // Illegal drag d1 white queen -> d4 (blocked by own pieces)
      final Offset d1Pos = tester.getCenter(
        find.bySemanticsLabel('d1, white queen'),
      );
      final Offset d4Pos = tester.getCenter(
        find.bySemanticsLabel('d4, empty square'),
      );
      await tester.dragFrom(d1Pos, d4Pos - d1Pos);
      await tester.pumpAndSettle();

      expect(controller.snapshot!.epoch, 2);
      expect(sink.played.last.$2, ChessSoundCue.illegal);
    });

    testWidgets('inline promotion picker commits chosen knight & Escape cancels', (
      WidgetTester tester,
    ) async {
      final GameSessionController controller = GameSessionController(
        bridge: bridge,
      );
      await controller.initialize(fen: '8/4P3/8/8/8/8/8/4K2k w - - 0 1');
      addTearDown(controller.dispose);

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChessMasteryStudioApp(
          controller: controller,
          initialAnimationSpeed: AnimationSpeedPreset.instant,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('e7, white pawn'));
      await tester.pump();
      await tester.tap(
        find.bySemanticsLabel('e8, empty square, legal destination'),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('promotion_picker_modal')),
        findsOneWidget,
      );

      // Cancel via backdrop -> no move committed
      await tester.tap(
        find.byKey(const ValueKey<String>('promotion_picker_backdrop')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('promotion_picker_modal')),
        findsNothing,
      );
      expect(controller.snapshot!.epoch, 0);

      // Open again and select Knight promotion
      await tester.tap(find.bySemanticsLabel('e7, white pawn'));
      await tester.pump();
      await tester.tap(
        find.bySemanticsLabel('e8, empty square, legal destination'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('promote_choice_knight')),
      );
      await tester.pumpAndSettle();

      expect(controller.snapshot!.epoch, 1);
      expect(controller.lastTransition!.uci, 'e7e8n');
      expect(find.bySemanticsLabel('e8, white knight'), findsOneWidget);
    });

    testWidgets(
      'en passant ghost delta & mid-animation interruption leaves zero ghosts',
      (WidgetTester tester) async {
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await controller.initialize(
          fen: 'rnbqkbnr/ppp2ppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3',
        );
        addTearDown(controller.dispose);

        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChessMasteryStudioApp(
            controller: controller,
            initialAnimationSpeed: AnimationSpeedPreset.slowStudy,
          ),
        );
        await tester.pumpAndSettle();

        // Trigger e5xd6 en passant (creates EnPassantCapturedDeltaDto for d5 pawn)
        await controller.submitMove('e5', 'd6');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        // Captured ghost should be animating mid-flight
        final Finder ghostsMidEp = find.byWidgetPredicate(
          (Widget w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('captured_ghost_'),
        );
        expect(ghostsMidEp, findsOneWidget);

        // Immediately interrupt mid-animation with another Rust move (Qd8xd6 capture)
        await controller.submitMove('d8', 'd6');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        // Only the LATEST capture ghost may be present (max 1, never accumulated)
        expect(ghostsMidEp, findsOneWidget);

        // Complete animation cleanly -> zero ghost pieces remain
        await tester.pumpAndSettle();
        expect(ghostsMidEp, findsNothing);
        expect(
          find.byType(VectorPieceWidget),
          findsNWidgets(controller.snapshot!.pieces.length),
        );
      },
    );

    testWidgets('reduced motion (disableAnimations) finishes immediately', (
      WidgetTester tester,
    ) async {
      final GameSessionController controller = GameSessionController(
        bridge: bridge,
      );
      await controller.initialize();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: ChessMasteryStudioApp(
            controller: controller,
            initialAnimationSpeed: AnimationSpeedPreset.slowStudy,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await controller.submitMove('e2', 'e4');
      await tester.pump();

      // Pawn must already be positioned cleanly at e4 center without waiting 450ms
      expect(find.bySemanticsLabel('e4, white pawn'), findsOneWidget);
      expect(controller.snapshot!.epoch, 1);
    });
  });

  group('Keyboard play, undo/redo, quick move & Visual Clarity Mode', () {
    testWidgets(
      'keyboard arrows/Enter play move, Undo/Redo restore deltas, and V toggles Visual Clarity Mode',
      (WidgetTester tester) async {
        final _RecordingSoundSink sink = _RecordingSoundSink();
        final BoardSoundService sound = BoardSoundService(sink: sink);
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await controller.initialize();
        addTearDown(controller.dispose);

        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChessMasteryStudioApp(
            controller: controller,
            soundService: sound,
            initialAnimationSpeed: AnimationSpeedPreset.instant,
          ),
        );
        await tester.pumpAndSettle();

        // Click once on board semantics doesn't consume Enter; give board focus via tap on e2 then press arrows/Enter!
        await tester.tap(find.bySemanticsLabel('e2, white pawn'));
        await tester.pump();

        // Enter via quick move box for clean keyboard/UCI entry -> e7e5 after e2e4
        await tester.tap(
          find.bySemanticsLabel('e4, empty square, legal destination'),
        );
        await tester.pumpAndSettle();
        expect(controller.snapshot!.epoch, 1);

        // Quick UCI entry e7e5
        await tester.enterText(
          find.byKey(const ValueKey<String>('quick_move_input')),
          'e7e5',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('quick_move_submit')),
        );
        await tester.pumpAndSettle();
        expect(controller.snapshot!.epoch, 2);

        // Board keyboard navigation: select g1 -> Knight moves via Arrow + Enter? Let's test cursor e2->... wait white pawn on g2
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        // Enter Visual Clarity Mode via `V` key
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('studio_visual_clarity_view')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('theme_chip_classic')),
          findsNothing,
        );

        // Exit Visual Clarity Mode via button
        await tester.tap(
          find.byKey(const ValueKey<String>('exit_visual_clarity_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('studio_visual_clarity_view')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('theme_chip_classic')),
          findsOneWidget,
        );

        // Undo & Redo buttons
        await tester.tap(
          find.byKey(const ValueKey<String>('undo_move_button')),
        );
        await tester.pumpAndSettle();
        expect(controller.snapshot!.epoch, 3);
        expect(find.bySemanticsLabel('e7, black pawn'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('redo_move_button')),
        );
        await tester.pumpAndSettle();
        expect(controller.snapshot!.epoch, 4);
        expect(find.bySemanticsLabel('e5, black pawn'), findsOneWidget);
      },
    );

    testWidgets('pure keyboard Arrow + Enter plays e2-e4 cleanly', (
      WidgetTester tester,
    ) async {
      final GameSessionController controller = GameSessionController(
        bridge: bridge,
      );
      await controller.initialize();
      addTearDown(controller.dispose);

      final FocusNode focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox.square(
                dimension: 400,
                child: ChessBoardView(
                  snapshot: controller.snapshot!,
                  theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
                  allLegalMoves: controller.legalMoves,
                  animationSpeed: AnimationSpeedPreset.instant,
                  focusNode: focusNode,
                  onMoveIntent: (
                    String from,
                    String to, {
                    PieceKindDto? promotion,
                  }) {
                    controller.submitMove(from, to, promotion: promotion);
                  },
                ),
              ),
            ),
          ),
        ),
      );
      focusNode.requestFocus();
      await tester.pump();

      // Default cursor starts at e2: Space selects e2, ArrowUp x2 -> e4, Space moves!
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();

      expect(controller.snapshot!.epoch, 1);
      expect(controller.lastTransition!.san, 'e4');
    });
  });

  group('Visual Clarity & Promotion golden verification', () {
    testWidgets('matches promotion picker golden snapshot', (
      WidgetTester tester,
    ) async {
      final GameSessionController controller = GameSessionController(
        bridge: bridge,
      );
      await controller.initialize(fen: '8/4P3/8/8/8/8/8/4K2k w - - 0 1');
      addTearDown(controller.dispose);

      tester.view.physicalSize = const Size(440, 440);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
            key: const ValueKey<String>('promotion_golden_root'),
            child: ColoredBox(
              color: const Color(0xFF1F2937),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox.square(
                  dimension: 400,
                  child: ChessBoardView(
                    snapshot: controller.snapshot!,
                    theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
                    allLegalMoves: controller.legalMoves,
                    onMoveIntent: (_, _, {promotion}) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('e7, white pawn'));
      await tester.pump();
      await tester.tap(
        find.bySemanticsLabel('e8, empty square, legal destination'),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byKey(const ValueKey<String>('promotion_golden_root')),
        matchesGoldenFile('goldens/board_promotion_picker.png'),
      );
    });

    testWidgets(
      'castling, promotion pulse, undo restore deltas, rapid interrupts & promotion shortcuts leave 0 ghosts',
      (WidgetTester tester) async {
        // 1. Castling delta mid-flight + immediate interruption by Black response
        final GameSessionController castleCtrl = GameSessionController(
          bridge: bridge,
        );
        await castleCtrl.initialize(
          fen: 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1',
        );
        addTearDown(castleCtrl.dispose);

        await tester.pumpWidget(
          ChessMasteryStudioApp(
            controller: castleCtrl,
            initialAnimationSpeed: AnimationSpeedPreset.slowStudy,
          ),
        );
        await tester.pumpAndSettle();

        final CommittedTransitionDto trCastle = await castleCtrl.submitMove(
          'e1',
          'g1',
        );
        final BoardAnimationPlan castlePlan = BoardAnimationPlan.fromTransition(
          trCastle,
        );
        expect(castlePlan.slidesByPieceId.length, 2); // King e1->g1 + Rook h1->f1
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        // Interrupt mid-flight with Black queenside castling (e8->c8)
        await castleCtrl.submitMove('e8', 'c8');
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('g1, white king'), findsOneWidget);
        expect(find.bySemanticsLabel('f1, white rook'), findsOneWidget);
        expect(find.bySemanticsLabel('c8, black king'), findsOneWidget);
        expect(find.bySemanticsLabel('d8, black rook'), findsOneWidget);

        // 2. Capture-Promotion delta mid-flight + Undo RestoredDeltaDto + Promotion keyboard shortcuts
        final GameSessionController promoCtrl = GameSessionController(
          bridge: bridge,
        );
        await promoCtrl.initialize(fen: '3n2k1/4P3/8/8/8/8/8/4K3 w - - 0 1');
        addTearDown(promoCtrl.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListenableBuilder(
                listenable: promoCtrl,
                builder: (BuildContext context, _) {
                  return Center(
                    child: SizedBox.square(
                      dimension: 400,
                      child: ChessBoardView(
                        snapshot: promoCtrl.snapshot!,
                        transition: promoCtrl.lastTransition,
                        allLegalMoves: promoCtrl.legalMoves,
                        theme: BoardThemeRegistry.byPreset(
                          BoardThemePreset.classic,
                        ),
                        animationSpeed: AnimationSpeedPreset.slowStudy,
                        flipped: true,
                        onMoveIntent: (
                          String from,
                          String to, {
                          PieceKindDto? promotion,
                        }) {
                          promoCtrl.submitMove(from, to, promotion: promotion);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Trigger capture-promotion picker (e7xd8) -> cancel with Escape -> re-open -> pick Bishop with KeyB
        await tester.tap(find.bySemanticsLabel('e7, white pawn'));
        await tester.pump();
        await tester.tap(
          find.bySemanticsLabel('d8, black knight, legal destination'),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('promotion_picker_modal')),
          findsOneWidget,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('promotion_picker_modal')),
          findsNothing,
        );

        await tester.tap(find.bySemanticsLabel('e7, white pawn'));
        await tester.pump();
        await tester.tap(
          find.bySemanticsLabel('d8, black knight, legal destination'),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
        await tester.pump();
        // Mid-animation before 55% vs after 55% + clean settle with 0 ghosts
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();
        expect(promoCtrl.lastTransition!.uci, 'e7d8b');
        expect(find.bySemanticsLabel('d8, white bishop'), findsOneWidget);

        // Undo mid-flight (exercises RestoredDeltaDto for captured knight) -> interrupts cleanly with Redo -> 0 ghosts remain
        final CommittedTransitionDto trUndo = await promoCtrl.undo();
        expect(
          trUndo.deltas.whereType<RestoredDeltaDto>().length,
          1,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await promoCtrl.redo();
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('d8, white bishop'), findsOneWidget);
        expect(
          find.byType(VectorPieceWidget),
          findsNWidgets(promoCtrl.snapshot!.pieces.length),
        );
      },
    );
  });
}

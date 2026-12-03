import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/ui/studio_shell.dart';
import 'package:chess_mastery_studio/src/video/game_to_video_studio_panel.dart';
import 'package:chess_mastery_studio/src/video/video_export_controller.dart';
import 'package:chess_mastery_studio/src/video/video_models.dart';
import 'package:chess_mastery_studio/src/video/video_mp4_writer.dart';
import 'package:flutter/material.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late StudioBridge bridge;

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Subphase 8.2.2 Game-to-Video Studio UI, Batch Conversion & Export', () {
    testWidgets(
      'navigates via Workspace Hub, picks GM Classic with attribution, imports active session, rejects illegal PGN, and exports 9:16 MP4 on mobile width without overflow',
      (WidgetTester tester) async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_video_822_ui_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        tester.view.physicalSize = const Size(390, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final GameSessionController session = GameSessionController(bridge: bridge);
        await session.initialize();
        await session.submitMove('e2', 'e4');
        await session.submitMove('e7', 'e5');

        final VideoExportController videoController = VideoExportController(
          bridge: bridge,
          previewStepInterval: const Duration(milliseconds: 50),
        )..fps = 12
          ..msPerPly = 250
          ..introMs = 200
          ..outroMs = 200;

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              videoController: videoController,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open Workspace Hub -> Game-to-Video Studio (2 taps cleanly on mobile).
        await tester.tap(
          find.byKey(const ValueKey<String>('open_workspace_hub_appbar_button')),
        );
        await tester.pumpAndSettle();

        final Finder openVideoBtn =
            find.byKey(const ValueKey<String>('open_video_studio_button'));
        await tester.ensureVisible(openVideoBtn);
        await tester.tap(openVideoBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('video_studio_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('video_capability_chip')),
          findsOneWidget,
        );

        // 1. Load directly from active Studio board session (1. e4 e5).
        final Finder useBoardBtn = find.byKey(
          const ValueKey<String>('video_source_current_session_button'),
        );
        await tester.ensureVisible(useBoardBtn);
        await tester.tap(useBoardBtn);
        await tester.pumpAndSettle();

        expect(videoController.plan, isNotNull);
        expect(videoController.plan!.frames.length, equals(3)); // start + 2 plies
        expect(
          find.byKey(const ValueKey<String>('video_preview_card')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Ply 0/2'),
          findsOneWidget,
        );

        // Step storyboard preview forward on live ChessBoardView.
        final Finder nextBtn =
            find.byKey(const ValueKey<String>('video_preview_next_button'));
        await tester.ensureVisible(nextBtn);
        await tester.tap(nextBtn);
        await tester.pumpAndSettle();
        expect(videoController.previewPlyIndex, equals(1));
        expect(find.textContaining('1. e4'), findsWidgets);

        // 2. Pick curated classic from GM Classics Library & preserve legal attribution.
        await videoController.ensureLibraryLoaded();
        await tester.pumpAndSettle();
        final Finder libraryDropdown = find.byKey(
          const ValueKey<String>('video_source_library_dropdown'),
        );
        await tester.ensureVisible(libraryDropdown);
        await tester.tap(libraryDropdown);
        await tester.pumpAndSettle();
        final firstClassic = videoController.libraryGames.first;
        await tester.tap(
          find.text('${firstClassic.title} (${firstClassic.year})').last,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('video_preview_attribution_banner')),
          findsOneWidget,
        );
        if (firstClassic.sourceAttribution.isNotEmpty) {
          expect(
            find.textContaining(firstClassic.sourceAttribution),
            findsWidgets,
          );
        }

        // 3. Reject illegal PGN via Rust chess_core and display clear error banner.
        final Finder pgnField =
            find.byKey(const ValueKey<String>('video_pgn_input_field'));
        await tester.ensureVisible(pgnField);
        await tester.enterText(pgnField, '1. e4 e5 2. Ke9# *');
        await tester.pump();
        final Finder validateBtn =
            find.byKey(const ValueKey<String>('video_build_plan_button'));
        await tester.ensureVisible(validateBtn);
        await tester.tap(validateBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('video_studio_error_banner')),
          findsOneWidget,
        );

        // 4. Switch to 9:16 portrait, enter valid PGN + export real MP4 + trigger Share/Save.
        await tester.enterText(
          pgnField,
          '[Event "UI Quick Clip"]\n[Source "Test Attribution Archive"]\n1. e4 e5 {King opening} 2. Nf3 *',
        );
        final Finder portraitChip =
            find.byKey(const ValueKey<String>('video_aspect_9x16'));
        await tester.ensureVisible(portraitChip);
        await tester.tap(portraitChip);
        await tester.pump();

        final String outMp4 =
            '${tempDir.path}${Platform.pathSeparator}studio_ui_export.mp4';
        final Finder outField =
            find.byKey(const ValueKey<String>('video_output_path_field'));
        await tester.ensureVisible(outField);
        await tester.enterText(outField, outMp4);
        await tester.pump();

        final Finder exportBtn =
            find.byKey(const ValueKey<String>('video_export_mp4_button'));
        await tester.ensureVisible(exportBtn);
        await tester.runAsync(() async {
          await tester.tap(exportBtn);
          await Future<void>.delayed(const Duration(milliseconds: 500));
          while (videoController.isBusy) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        });
        await tester.pumpAndSettle();

        expect(videoController.plan!.aspect, equals(VideoAspectPresetDto.portrait9x16));
        expect(videoController.plan!.width, equals(720));
        expect(videoController.plan!.height, equals(1280));
        expect(File(outMp4).existsSync(), isTrue);
        expect(
          find.byKey(const ValueKey<String>('video_export_result_card')),
          findsOneWidget,
        );

        final Mp4InspectionReport mp4Report =
            Mp4Inspector.inspectBytes(File(outMp4).readAsBytesSync());
        expect(mp4Report.isValidContainer, isTrue);
        expect(mp4Report.audioCodecTag, equals('sowt'));

        final Finder shareBtn =
            find.byKey(const ValueKey<String>('video_share_export_button'));
        await tester.ensureVisible(shareBtn);
        await tester.runAsync(() async {
          await tester.tap(shareBtn);
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Ready on disk'), findsOneWidget);

        // Close overlay cleanly & verify dispose safety.
        final Finder closeBtn =
            find.byKey(const ValueKey<String>('video_studio_close_button'));
        await tester.ensureVisible(closeBtn);
        await tester.tap(closeBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('video_studio_panel')),
          findsNothing,
        );

        videoController.dispose();
        session.dispose();
      },
    );

    testWidgets(
      'supports multi-game batch queue PGN splitting, isolates invalid items, loads local .pgn file, and cancels cleanly',
      (WidgetTester tester) async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_video_822_batch_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Write a real local .pgn file to test disk loading.
        final File pgnFile =
            File('${tempDir.path}${Platform.pathSeparator}sample_game.pgn')
              ..writeAsStringSync('''
[Event "Disk Load Test"]
[White "Player A"]
[Black "Player B"]
[Source "Local Test File"]

1. d4 d5 2. c4 e6 *
''');

        final VideoExportController controller = VideoExportController(bridge: bridge)
          ..fps = 12
          ..msPerPly = 250
          ..introMs = 150
          ..outroMs = 150;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: 400,
                    child: GameToVideoStudioPanel(
                      controller: controller,
                      theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Load local .pgn file via panel control.
        final Finder filePathField =
            find.byKey(const ValueKey<String>('video_pgn_file_path_field'));
        await tester.enterText(filePathField, pgnFile.path);
        final Finder loadFileBtn =
            find.byKey(const ValueKey<String>('video_load_pgn_file_button'));
        await tester.ensureVisible(loadFileBtn);
        await tester.runAsync(() async {
          await tester.tap(loadFileBtn);
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();
        expect(controller.plan, isNotNull);
        expect(controller.plan!.title, equals('Player A vs Player B'));
        expect(controller.plan!.sourceAttribution, equals('Local Test File'));

        // 2. Paste multi-game PGN collection containing 2 valid games and 1 invalid game.
        const String multiPgn = '''
[Event "Batch One"]
[White "W1"]
[Black "B1"]
1. e4 e5 2. Bc4 *

[Event "Batch Invalid"]
[White "Bad"]
[Black "Move"]
1. e4 e9 *

[Event "Batch Three"]
[White "W3"]
[Black "B3"]
1. c4 c5 *
''';
        final int queuedCount = controller.enqueueRawPgnCollection(
          rawPgnText: multiPgn,
          outputDirectory: tempDir.path,
          defaultSourceAttribution: 'Batch Collection Attribution',
        );
        expect(queuedCount, equals(3));
        await tester.pumpAndSettle();

        expect(controller.batchQueue.length, equals(3));
        expect(
          find.byKey(const ValueKey<String>('video_batch_item_batch_1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('video_batch_item_batch_2')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('video_batch_item_batch_3')),
          findsOneWidget,
        );

        await tester.runAsync(() async {
          await controller.runBatchQueue();
        });
        await tester.pumpAndSettle();

        expect(controller.batchCompletedCount, equals(2));
        expect(
          controller.batchQueue[0].status,
          equals(VideoBatchItemStatus.completed),
        );
        expect(
          controller.batchQueue[1].status,
          equals(VideoBatchItemStatus.failed),
        );
        expect(
          controller.batchQueue[2].status,
          equals(VideoBatchItemStatus.completed),
        );
        expect(File(controller.batchQueue[0].outputPath).existsSync(), isTrue);
        expect(File(controller.batchQueue[1].outputPath).existsSync(), isFalse);
        expect(File(controller.batchQueue[2].outputPath).existsSync(), isTrue);

        // Clear and test cooperative cancel mid-batch leaves 0 .part orphans.
        controller.clearBatchQueue();
        controller.enqueueRawPgnCollection(
          rawPgnText: '''
[Event "Cancel One"]
1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 *

[Event "Cancel Two"]
1. d4 d5 *
''',
          outputDirectory: tempDir.path,
        );
        await tester.runAsync(() async {
          final Future<List<VideoBatchQueueItem>> runFuture =
              controller.runBatchQueue();
          await Future<void>.delayed(const Duration(milliseconds: 20));
          controller.cancelBatch();
          await runFuture;
        });
        await tester.pumpAndSettle();

        final List<FileSystemEntity> partOrphans = tempDir
            .listSync()
            .where((FileSystemEntity f) => f.path.endsWith('.part'))
            .toList();
        expect(partOrphans, isEmpty);

        controller.dispose();
      },
    );

    testWidgets(
      'supports Rewind, End, Step, Loop, Playback Speed, Export Pace, and Move Annotation Card controls',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final VideoExportController controller = VideoExportController(
          bridge: bridge,
          previewStepInterval: const Duration(milliseconds: 60),
        );
        addTearDown(controller.dispose);

        await tester.runAsync(() async {
          await controller.buildPlan(
            pgn: '''
[Event "Annotated Control Study"]
[White "Reti"]
[Black "Bogoljubow"]
[Result "1-0"]

1. Nf3 {Attacks e5 and d4 without committing center pawns.} d5 {Claims central space.} 2. c4 {Challenges the d5 outpost immediately.} *
''',
            title: 'Reti Study',
            sourceAttribution: 'Annotated Test Game',
          );
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 440,
                  child: GameToVideoStudioPanel(
                    controller: controller,
                    theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Annotation card visible at root
        expect(
          find.byKey(const ValueKey<String>('video_preview_annotation_card')),
          findsOneWidget,
        );

        // Adjust export move pace via chip
        final Finder pace2500 = find.byKey(const ValueKey<String>('video_pace_2500'));
        await tester.ensureVisible(pace2500);
        await tester.tap(pace2500);
        await tester.pumpAndSettle();
        expect(controller.msPerPly, equals(2500));

        // Adjust playback speed to 0.5x and verify effective interval slows 2x
        final Finder speed05 = find.byKey(const ValueKey<String>('video_speed_0_5'));
        await tester.ensureVisible(speed05);
        await tester.tap(speed05);
        await tester.pumpAndSettle();
        expect(controller.playbackSpeed, equals(0.5));
        expect(
          controller.effectivePreviewInterval.inMilliseconds,
          equals(120),
        );

        // Step Forward -> shows move 1 annotation
        final Finder nextBtn =
            find.byKey(const ValueKey<String>('video_preview_next_button'));
        await tester.ensureVisible(nextBtn);
        await tester.tap(nextBtn);
        await tester.pumpAndSettle();
        expect(controller.previewPlyIndex, equals(1));
        expect(
          find.textContaining('Attacks e5 and d4 without committing center pawns.'),
          findsOneWidget,
        );

        // Jump to End -> Rewind -> Toggle Loop
        final Finder endBtn =
            find.byKey(const ValueKey<String>('video_preview_end_button'));
        await tester.ensureVisible(endBtn);
        await tester.tap(endBtn);
        await tester.pumpAndSettle();
        expect(
          controller.previewPlyIndex,
          equals(controller.plan!.frames.length - 1),
        );

        final Finder rewindBtn =
            find.byKey(const ValueKey<String>('video_preview_rewind_button'));
        await tester.ensureVisible(rewindBtn);
        await tester.tap(rewindBtn);
        await tester.pumpAndSettle();
        expect(controller.previewPlyIndex, equals(0));

        final Finder loopChip =
            find.byKey(const ValueKey<String>('video_preview_loop_toggle'));
        await tester.ensureVisible(loopChip);
        await tester.tap(loopChip);
        await tester.pumpAndSettle();
        expect(controller.loopPlayback, isTrue);

        // Loop wraps cleanly when stepping Next from End
        controller.jumpToEnd();
        await tester.pumpAndSettle();
        controller.nextPreviewPly();
        await tester.pumpAndSettle();
        expect(controller.previewPlyIndex, equals(0));

        // Move timeline chips visible and clickable
        expect(
          find.byKey(const ValueKey<String>('video_preview_move_chips')),
          findsOneWidget,
        );
      },
    );
  });
}

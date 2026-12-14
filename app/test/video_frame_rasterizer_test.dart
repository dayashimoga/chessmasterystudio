import 'dart:io';
import 'dart:typed_data';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/video/video_frame_rasterizer.dart';
import 'package:chess_mastery_studio/src/video/video_models.dart';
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

  group('Subphase 8.1.1 Video Timeline & Bounded-Memory Offscreen Rasterizer', () {
    test(
      'builds authoritative FFI timeline for castling, en passant, promotion, checkmate & rejects blank PGN',
      () async {
        const String epPromoCastlePgn = '''
[Event "Complete Special Moves"]
[White "Morphy, Paul"]
[Black "Tester"]
[Result "1-0"]

1. e4 a6 {Opening move} 2. e5 d5 3. exd6 Nf6 4. dxc7 Qd7 5. cxb8=Q e6 6. Nf3 Be7 7. Be2 O-O 8. O-O 1-0
''';
        final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
          const VideoRenderRequestDto(
            pgn: epPromoCastlePgn,
            aspect: VideoAspectPresetDto.landscape16x9,
            resolution: VideoResolutionPresetDto.fullHd1080p,
            fps: 30,
            msPerPly: 600,
            introMs: 300,
            outroMs: 900,
          ),
        );

        expect(plan.width, equals(1920));
        expect(plan.height, equals(1080));
        expect(plan.totalPlies, equals(15));
        expect(plan.frames.length, equals(16));
        expect(plan.frames[0].san, equals('Start'));
        expect(plan.frames[2].comment, equals('Opening move'));
        expect(plan.frames[5].san, equals('exd6'));
        expect(plan.frames[9].san, equals('cxb8=Q'));
        expect(plan.frames[15].san, equals('O-O'));
        expect(plan.frames[11].arrowFrom, equals('g1'));
        expect(plan.frames[11].arrowTo, equals('f3'));

        final VideoRenderPlanDto matePlan = await bridge.buildVideoRenderPlan(
          const VideoRenderRequestDto(
            pgn: '[White "Morphy"]\n[Black "Duke"]\n[Result "1-0"]\n1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0',
          ),
        );
        expect(matePlan.frames[7].san, equals('Qxf7#'));
        expect(matePlan.frames[7].checkingKingSquare, equals('e8'));

        final int summedFrames = plan.frames.fold<int>(
          0,
          (int sum, VideoPlyFrameSpecDto f) => sum + f.frameCount,
        );
        expect(plan.totalFrames, equals(summedFrames));

        await expectLater(
          () => bridge.buildVideoRenderPlan(
            const VideoRenderRequestDto(pgn: '   '),
          ),
          throwsA(isA<BridgeException>()),
        );
      },
    );

    test(
      'rasterizes initial + every White & Black ply offscreen into single reusable RGBA buffer (1-frame memory bound)',
      () async {
        const String pgn = '''
[Event "Opera Miniature"]
[White "Paul Morphy"]
[Black "Duke Karl"]
[Result "1-0"]

1. e4 e5 {King pawn symmetry} 2. Nc3 d6 3. Bc4 Bg4 4. Nf3 g6 5. Nxe5 Bxd1 6. Bxf7+ Ke7 7. Nd5# 1-0
''';
        for (final VideoAspectPresetDto aspect in VideoAspectPresetDto.values) {
          final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
            VideoRenderRequestDto(
              pgn: pgn,
              aspect: aspect,
              resolution: VideoResolutionPresetDto.hd720p,
              fps: 24,
              msPerPly: 400,
              introMs: 250,
              outroMs: 500,
            ),
          );

          final VideoFrameRasterizer rasterizer = VideoFrameRasterizer();
          final List<int> renderedPlies = <int>[];
          final List<int> bufferAddresses = <int>[];

          final int count = await rasterizer.streamPlanFrames(
            plan: plan,
            theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
            onPlyFrame: (VideoRasterizedFrame frame) async {
              renderedPlies.add(frame.ply);
              bufferAddresses.add(identityHashCode(frame.rgbaBytes));
              expect(frame.width, equals(plan.width));
              expect(frame.height, equals(plan.height));
              expect(
                frame.rgbaBytes.lengthInBytes,
                equals(plan.width * plan.height * 4),
              );
              expect(frame.nonTransparentPixelSampleCount, greaterThan(100));
            },
          );

          // 100% 1-ply == 1 authoritative frame parity
          expect(count, equals(plan.frames.length));
          expect(
            renderedPlies,
            equals(List<int>.generate(plan.frames.length, (int i) => i)),
          );
          // Strict bounded memory: allocated strictly ONCE regardless of ply count!
          expect(rasterizer.totalBufferAllocations, equals(1));
          expect(
            rasterizer.peakAllocatedBufferBytes,
            equals(plan.width * plan.height * 4),
          );
          expect(bufferAddresses.toSet().length, equals(1));
        }
      },
    );

    test(
      'VideoCpuRasterizer (forceCpuRasterizer) renders distinct board, pieces, arrows & annotations across all aspect presets',
      () async {
        const String pgn = '''
[Event "CPU Rasterizer Test"]
[White "Reti"]
[Black "Bogoljubow"]
[Result "1-0"]

1. Nf3 {Hypermodern flank control} Nf6 2. c4 e6 *
''';
        for (final VideoAspectPresetDto aspect
            in VideoAspectPresetDto.values) {
          final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
            VideoRenderRequestDto(
              pgn: pgn,
              aspect: aspect,
              resolution: VideoResolutionPresetDto.hd720p,
              fps: 24,
              msPerPly: 600,
              includeArrows: true,
              includeAnnotations: true,
              sourceAttribution: 'CPU Rasterizer Verification',
            ),
          );
          final VideoFrameRasterizer rasterizer = VideoFrameRasterizer();
          final VideoRasterizedFrame frame = await rasterizer.rasterizePlyFrame(
            plan: plan,
            plySpec: plan.frames[1],
            theme: BoardThemeRegistry.byPreset(BoardThemePreset.wooden),
            forceCpuRasterizer: true,
          );
          final Uint8List rgba = frame.rgbaBytes;
          final Set<int> distinctColors = <int>{};
          for (int i = 0; i < rgba.lengthInBytes; i += 97 * 4) {
            final int packed =
                (rgba[i] << 16) | (rgba[i + 1] << 8) | rgba[i + 2];
            distinctColors.add(packed);
          }
          expect(distinctColors.length, greaterThan(10));
          expect(rasterizer.totalBufferAllocations, equals(1));
        }
      },
    );

    test(
      'Subphase 15.2.1 VideoCpuRasterizer renders distinct procedural silhouettes across all 4 VectorPieceStyles',
      () async {
        const String pgn = '''
[Event "Style Parity Test"]
[White "Capablanca"]
[Black "Marshall"]
[Result "*"]

1. e4 e5 2. Nf3 Nc6 3. Bb5 *
''';
        final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
          VideoRenderRequestDto(
            pgn: pgn,
            aspect: VideoAspectPresetDto.landscape16x9,
            resolution: VideoResolutionPresetDto.hd720p,
            fps: 24,
            msPerPly: 600,
            includeArrows: false,
            includeAnnotations: false,
            sourceAttribution: 'Style Verification',
          ),
        );

        final StudioBoardTheme theme = BoardThemeRegistry.byPreset(
          BoardThemePreset.classic,
        );
        final Map<VectorPieceStyle, int> checksumsByStyle =
            <VectorPieceStyle, int>{};

        for (final VectorPieceStyle style in VectorPieceStyle.values) {
          final VideoFrameRasterizer rasterizer = VideoFrameRasterizer();
          final VideoRasterizedFrame frame = await rasterizer.rasterizePlyFrame(
            plan: plan,
            plySpec: plan.frames.last,
            theme: theme,
            pieceStyle: style,
            forceCpuRasterizer: true,
          );
          final Uint8List rgba = frame.rgbaBytes;
          int hash = 0x811c9dc5;
          for (int i = 0; i < rgba.lengthInBytes; i += 4) {
            hash ^= rgba[i] ^ (rgba[i + 1] << 8) ^ (rgba[i + 2] << 16);
            hash = (hash * 0x01000193) & 0x7FFFFFFF;
          }
          checksumsByStyle[style] = hash;
        }

        // All 4 piece styles (classicStaunton, minimalGeometric, modernNeo, tournamentClub)
        // must produce visibly distinct pixel output on the same board frame.
        expect(checksumsByStyle.values.toSet().length, equals(4));
      },
    );
  });
}

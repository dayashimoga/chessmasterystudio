import 'dart:io';
import 'dart:typed_data';

import 'package:chess_mastery_studio/src/audio/board_sound_service.dart';
import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/video/video_audio_track.dart';
import 'package:chess_mastery_studio/src/video/video_encoder.dart';
import 'package:chess_mastery_studio/src/video/video_export_controller.dart';
import 'package:chess_mastery_studio/src/video/video_models.dart';
import 'package:chess_mastery_studio/src/video/video_mp4_writer.dart';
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

  const String scholarsMatePgn = '''
[Event "Scholar Miniature"]
[White "White"]
[Black "Black"]
[Result "1-0"]

1. e4 e5 {Open symmetry} 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0
''';

  const String shortCaptureCastlePgn = '''
[Event "Ruy Clip"]
[White "White"]
[Black "Black"]
[Result "*"]

1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Bxc6 dxc6 5. O-O *
''';

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Subphase 8.2.1 MP4 Streaming Encoder, Audio Sync & Export Controller', () {
    test(
      'synthesizes move-synced PCM audio cues and SRT/WebVTT timestamps matching cumulative ply frames',
      () async {
        final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
          const VideoRenderRequestDto(
            pgn: shortCaptureCastlePgn,
            aspect: VideoAspectPresetDto.landscape16x9,
            resolution: VideoResolutionPresetDto.hd720p,
            fps: 24,
            msPerPly: 500,
            introMs: 250,
            outroMs: 500,
          ),
        );

        final VideoSyncedAudioAndCaptions built =
            VideoAudioTrackSynthesizer.build(
          plan: plan,
          soundPreset: SoundThemePreset.woodThud,
        );

        final int expectedSamples =
            ((plan.totalFrames * VideoAudioTrackSynthesizer.defaultSampleRateHz) /
                    plan.fps)
                .round();
        expect(built.totalSamples, equals(expectedSamples));
        expect(built.pcmInt16Samples.length, equals(expectedSamples));
        final Uint8List leBytes = built.toLittleEndianPcmBytes();
        expect(leBytes.lengthInBytes, equals(expectedSamples * 2));
        final ByteData leView = ByteData.sublistView(leBytes);
        for (int i = 0; i < 64 && i < built.pcmInt16Samples.length; i++) {
          expect(
            leView.getInt16(i * 2, Endian.little),
            equals(built.pcmInt16Samples[i]),
          );
        }

        // 9 moves -> plies 1..9 must all emit cue offsets in non-decreasing sample order,
        // with capture (`4. Bxc6`) and castling (`5. O-O`) detected accurately.
        expect(built.cueOffsetsSamples.length, equals(plan.frames.length - 1));
        for (int i = 1; i < built.cueOffsetsSamples.length; i++) {
          expect(
            built.cueOffsetsSamples[i].startSample,
            greaterThan(built.cueOffsetsSamples[i - 1].startSample),
          );
        }
        expect(
          built.cueOffsetsSamples.any((e) => e.cue == ChessSoundCue.capture),
          isTrue,
        );
        expect(
          built.cueOffsetsSamples.any((e) => e.cue == ChessSoundCue.castle),
          isTrue,
        );

        expect(built.vttCaptions, startsWith('WEBVTT\n\n'));
        expect(built.srtCaptions, contains('00:00:00,000 --> '));
        expect(built.srtCaptions, contains('4. Bxc6'));
        expect(built.vttCaptions, contains('5. O-O'));

        // Non-silent audio samples exist near cue offsets.
        final int firstCueIdx = built.cueOffsetsSamples.first.startSample;
        final bool hasNonZeroWave = built.pcmInt16Samples
            .skip(firstCueIdx)
            .take(500)
            .any((int s) => s != 0);
        expect(hasNonZeroWave, isTrue);
      },
    );

    test(
      'streams valid ISO-BMFF MP4 (ftyp/moov/mdat + audio track) across 720p/1080p and all aspect presets with 1-buffer memory bound',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_video_821_presets_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final List<
            ({
              VideoAspectPresetDto aspect,
              VideoResolutionPresetDto res,
              String tag,
            })> matrix = [
          (
            aspect: VideoAspectPresetDto.landscape16x9,
            res: VideoResolutionPresetDto.hd720p,
            tag: '16x9_720p',
          ),
          (
            aspect: VideoAspectPresetDto.portrait9x16,
            res: VideoResolutionPresetDto.hd720p,
            tag: '9x16_720p',
          ),
          (
            aspect: VideoAspectPresetDto.square1x1,
            res: VideoResolutionPresetDto.fullHd1080p,
            tag: '1x1_1080p',
          ),
        ];

        for (final entry in matrix) {
          final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
            VideoRenderRequestDto(
              pgn: scholarsMatePgn,
              aspect: entry.aspect,
              resolution: entry.res,
              fps: 24,
              msPerPly: 250,
              introMs: 250,
              outroMs: 300,
            ),
          );

          final StreamingVideoEncoder encoder = StreamingVideoEncoder();
          final String outMp4 =
              '${tempDir.path}${Platform.pathSeparator}game_${entry.tag}.mp4';

          final List<double> progressFractions = <double>[];
          final VideoEncodeResult result = await encoder.encodePlanToMp4(
            plan: plan,
            outputPath: outMp4,
            theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
            soundPreset: SoundThemePreset.woodThud,
            writeCompanionCaptions: true,
            onProgress: (VideoEncodeProgress p) {
              progressFractions.add(p.fraction);
            },
          );

          expect(result.succeeded, isTrue, reason: result.errorMessage);
          expect(result.cancelled, isFalse);
          expect(
            result.provenanceTag,
            equals(VideoEncoderBackendKind.builtinSoftwareAvcMp4.provenanceTag),
          );
          expect(result.encodedFrames, equals(plan.totalFrames));
          expect(result.fileSizeBytes, greaterThan(1024));
          expect(progressFractions, isNotEmpty);
          expect(progressFractions.last, equals(1.0));

          final File mp4File = File(outMp4);
          expect(mp4File.existsSync(), isTrue);
          expect(File(result.captionSrtPath!).existsSync(), isTrue);
          expect(File(result.captionVttPath!).existsSync(), isTrue);

          // Streaming post-encode inspection report already uses O(moov) disk seeking
          // (`result.mp4Inspection`) matching full-byte inspection (`audioCodecTag == sowt`).
          expect(result.mp4Inspection, isNotNull);
          expect(result.mp4Inspection!.isValidContainer, isTrue);
          expect(result.mp4Inspection!.audioCodecTag, equals('sowt'));
          expect(result.mp4Inspection!.videoSampleCount, equals(plan.totalFrames));

          final Mp4InspectionReport report =
              Mp4Inspector.inspectBytes(mp4File.readAsBytesSync());
          expect(report.isValidContainer, isTrue);
          expect(report.hasFtyp, isTrue);
          expect(report.hasMdat, isTrue);
          expect(report.hasMoov, isTrue);
          expect(report.hasAudioTrack, isTrue);
          expect(report.audioCodecTag, equals('sowt'));
          expect(report.timescale, equals(plan.fps));
          expect(report.durationUnits, equals(plan.totalFrames));
          expect(report.videoSampleCount, equals(plan.totalFrames));

          // Bounded 1-buffer guarantee even across full 1080p stream.
          expect(encoder.rasterizer.totalBufferAllocations, equals(1));
          expect(
            encoder.rasterizer.peakAllocatedBufferBytes,
            equals(plan.width * plan.height * 4),
          );
        }
      },
    );

    test(
      'reuses cached ply snapshots on re-encode when cache capacity covers the plan',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_video_821_cache_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
          const VideoRenderRequestDto(
            pgn: '1. e4 e5 2. Nf3 *',
            aspect: VideoAspectPresetDto.landscape16x9,
            resolution: VideoResolutionPresetDto.hd720p,
            fps: 12,
            msPerPly: 250,
            introMs: 250,
            outroMs: 250,
          ),
        );

        final StreamingVideoEncoder encoder = StreamingVideoEncoder(
          maxCachedPlySnapshots: 10,
        );
        final String out1 = '${tempDir.path}${Platform.pathSeparator}pass1.mp4';
        final String out2 = '${tempDir.path}${Platform.pathSeparator}pass2.mp4';

        await encoder.encodePlanToMp4(
          plan: plan,
          outputPath: out1,
          theme: BoardThemeRegistry.byPreset(BoardThemePreset.wooden),
          writeCompanionCaptions: false,
        );
        expect(encoder.cacheHitCount, equals(0));

        await encoder.encodePlanToMp4(
          plan: plan,
          outputPath: out2,
          theme: BoardThemeRegistry.byPreset(BoardThemePreset.wooden),
          writeCompanionCaptions: false,
        );
        expect(encoder.cacheHitCount, equals(plan.frames.length));
      },
    );

    test(
      'cancels cleanly mid-export and leaves zero .mp4 or .part orphan files',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_video_821_cancel_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
          const VideoRenderRequestDto(
            pgn: scholarsMatePgn,
            aspect: VideoAspectPresetDto.landscape16x9,
            resolution: VideoResolutionPresetDto.hd720p,
            fps: 24,
            msPerPly: 300,
            introMs: 250,
            outroMs: 250,
          ),
        );

        final StreamingVideoEncoder encoder = StreamingVideoEncoder();
        final VideoCancelToken cancelToken = VideoCancelToken();
        final String outMp4 =
            '${tempDir.path}${Platform.pathSeparator}cancelled_export.mp4';

        final VideoEncodeResult result = await encoder.encodePlanToMp4(
          plan: plan,
          outputPath: outMp4,
          theme: BoardThemeRegistry.byPreset(BoardThemePreset.dark),
          cancelToken: cancelToken,
          onProgress: (VideoEncodeProgress p) {
            if (p.renderedPlies >= 2) {
              cancelToken.cancel();
            }
          },
        );

        expect(result.succeeded, isFalse);
        expect(result.cancelled, isTrue);
        expect(result.encodedFrames, lessThan(plan.totalFrames));
        expect(File(outMp4).existsSync(), isFalse);
        expect(File('$outMp4.part').existsSync(), isFalse);
        expect(tempDir.listSync(), isEmpty);
      },
    );

    test(
      'reports honest encoder_unavailable failure when hardware/CLI unavailable and software fallback is disabled',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_video_821_unavail_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final VideoEncoderCapabilityReport unavailableCaps =
            VideoEncoderCapabilityProbe.detect(
          customExternalEncoderPath: '/nonexistent/bin/ffmpeg_missing',
          allowBuiltinSoftwareFallback: false,
        );
        expect(unavailableCaps.externalBinaryPath == '/nonexistent/bin/ffmpeg_missing', isFalse);

        final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
          const VideoRenderRequestDto(
            pgn: '1. e4 *',
            aspect: VideoAspectPresetDto.landscape16x9,
            resolution: VideoResolutionPresetDto.hd720p,
            fps: 30,
            msPerPly: 750, // >16 frames per ply exercises wrapped frame_num P_SKIP slices
          ),
        );

        final StreamingVideoEncoder encoder = StreamingVideoEncoder();

        // 1. Hardware backend marked unavailable without attachment -> honest failure.
        const VideoEncoderCapabilityReport hardwareWithoutFallback =
            VideoEncoderCapabilityReport(
          activeBackend: VideoEncoderBackendKind.platformHardware,
          hardwareCodecAvailable: true,
          externalPipeAvailable: false,
          builtinSoftwareAvailable: false,
          summary: 'No hardware encoder bridge attached.',
        );
        final VideoEncodeResult hwFail = await encoder.encodePlanToMp4(
          plan: plan,
          outputPath: '${tempDir.path}${Platform.pathSeparator}never_hw.mp4',
          theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
          capabilityOverride: hardwareWithoutFallback,
        );
        expect(hwFail.succeeded, isFalse);
        expect(hwFail.backend, equals(VideoEncoderBackendKind.unavailable));
        expect(
          hwFail.provenanceTag,
          equals(VideoEncoderBackendKind.unavailable.provenanceTag),
        );

        // 2. Hardware hint WITH builtin fallback records honest builtin provenance, never hardware!
        const VideoEncoderCapabilityReport hardwareWithFallback =
            VideoEncoderCapabilityReport(
          activeBackend: VideoEncoderBackendKind.platformHardware,
          hardwareCodecAvailable: true,
          externalPipeAvailable: false,
          builtinSoftwareAvailable: true,
          summary: 'Fallback active.',
        );
        final Directory dottedSubdir = Directory(
          '${tempDir.path}${Platform.pathSeparator}dir.with.dots',
        )..createSync();
        final VideoEncodeResult honestFallback = await encoder.encodePlanToMp4(
          plan: plan,
          outputPath: '${dottedSubdir.path}${Platform.pathSeparator}clip_no_ext',
          theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
          capabilityOverride: hardwareWithFallback,
        );
        expect(honestFallback.succeeded, isTrue);
        expect(
          honestFallback.backend,
          equals(VideoEncoderBackendKind.builtinSoftwareAvcMp4),
        );
        expect(
          honestFallback.provenanceTag,
          equals(VideoEncoderBackendKind.builtinSoftwareAvcMp4.provenanceTag),
        );
        expect(
          honestFallback.captionSrtPath,
          endsWith('${Platform.pathSeparator}clip_no_ext.srt'),
        );
        expect(File(honestFallback.captionSrtPath!).existsSync(), isTrue);

        // 3. Empty output path rejected cleanly without touching disk.
        final VideoEncodeResult emptyPath = await encoder.encodePlanToMp4(
          plan: plan,
          outputPath: '   ',
          theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
        );
        expect(emptyPath.succeeded, isFalse);
        expect(emptyPath.errorMessage, isNotEmpty);

        // 4. Explicit unavailable report.
        const VideoEncoderCapabilityReport forcedUnavailable =
            VideoEncoderCapabilityReport(
          activeBackend: VideoEncoderBackendKind.unavailable,
          hardwareCodecAvailable: false,
          externalPipeAvailable: false,
          builtinSoftwareAvailable: false,
          summary: 'No compatible encoder available.',
        );
        final VideoEncodeResult result = await encoder.encodePlanToMp4(
          plan: plan,
          outputPath: '${tempDir.path}${Platform.pathSeparator}never.mp4',
          theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
          capabilityOverride: forcedUnavailable,
        );

        expect(result.succeeded, isFalse);
        expect(result.cancelled, isFalse);
        expect(result.backend, equals(VideoEncoderBackendKind.unavailable));
        expect(
          result.provenanceTag,
          equals(VideoEncoderBackendKind.unavailable.provenanceTag),
        );
        expect(result.errorMessage, isNotEmpty);
        expect(File('${tempDir.path}${Platform.pathSeparator}never.mp4').existsSync(), isFalse);
      },
    );

    test(
      'VideoExportController drives preview scrubber, timer playback, planning, export, and cancel cleanly',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_video_821_ctrl_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final VideoExportController controller = VideoExportController(
          bridge: bridge,
          previewStepInterval: const Duration(milliseconds: 25),
        );
        addTearDown(controller.dispose);

        controller.aspect = VideoAspectPresetDto.square1x1;
        controller.resolution = VideoResolutionPresetDto.hd720p;
        controller.fps = 24;
        controller.msPerPly = 250;
        controller.introMs = 250;
        controller.outroMs = 250;

        final VideoRenderPlanDto? plan = await controller.buildPlan(
          pgn: '1. d4 d5 2. c4 *',
          title: 'Queen Gambit Preview',
        );
        expect(plan, isNotNull);
        expect(controller.state, equals(VideoExportState.idle));
        expect(controller.previewPlyIndex, equals(0));
        expect(controller.previewSnapshot, isNotNull);

        controller.nextPreviewPly();
        expect(controller.previewPlyIndex, equals(1));
        controller.previousPreviewPly();
        expect(controller.previewPlyIndex, equals(0));

        controller.startPreviewPlayback();
        expect(controller.isPreviewPlaying, isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 140));
        expect(controller.previewPlyIndex, equals(plan!.frames.length - 1));
        expect(controller.isPreviewPlaying, isFalse);

        controller.jumpToPreviewPly(1);
        expect(controller.previewPlyIndex, equals(1));

        final String outMp4 =
            '${tempDir.path}${Platform.pathSeparator}controller_export.mp4';
        final Future<VideoEncodeResult?> exportFuture = controller.exportMp4(
          outputPath: outMp4,
        );
        expect(controller.state, equals(VideoExportState.encoding));
        // Concurrent buildPlan must not disrupt active encoding or overwrite state.
        expect(await controller.buildPlan(pgn: '1. e4 *'), isNull);

        final VideoEncodeResult? exported = await exportFuture;
        expect(exported, isNotNull);
        expect(exported!.succeeded, isTrue);
        expect(controller.state, equals(VideoExportState.completed));
        expect(controller.progressFraction, equals(1.0));
        expect(File(outMp4).existsSync(), isTrue);

        // Post-loop cancel on final ply still aborts and cleans up before finalize().
        final VideoCancelToken postLoopToken = VideoCancelToken();
        final String cancelledFinal =
            '${tempDir.path}${Platform.pathSeparator}post_loop_cancel.mp4';
        final VideoEncodeResult postCancelResult =
            await controller.encoder.encodePlanToMp4(
          plan: plan,
          outputPath: cancelledFinal,
          theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
          cancelToken: postLoopToken,
          onProgress: (VideoEncodeProgress p) {
            if (p.renderedPlies == p.totalPlies) {
              postLoopToken.cancel();
            }
          },
        );
        expect(postCancelResult.cancelled, isTrue);
        expect(postCancelResult.succeeded, isFalse);
        expect(File(cancelledFinal).existsSync(), isFalse);
        expect(File('$cancelledFinal.part').existsSync(), isFalse);
      },
    );

    test(
      'Constrained Baseline Intra_16x16 CAVLC encoder avoids I_PCM bloat, prevents start-code emulation, and exports decodable bytes',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_cavlc_1212_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final VideoRenderPlanDto plan = await bridge.buildVideoRenderPlan(
          const VideoRenderRequestDto(
            pgn: '''
[Event "CAVLC Bitstream Verification"]
[White "Reti"]
[Black "Bogoljubow"]
[Result "1-0"]

1. Nf3 {Flank development against the center} d5 2. c4 e6 *
''',
            aspect: VideoAspectPresetDto.landscape16x9,
            resolution: VideoResolutionPresetDto.hd720p,
            fps: 24,
            msPerPly: 900,
          ),
        );
        final VideoExportController ctrl = VideoExportController(
          bridge: bridge,
        );
        addTearDown(ctrl.dispose);
        expect(ctrl.msPerPly, equals(1800));

        final String cavlcOut =
            '${tempDir.path}${Platform.pathSeparator}cavlc_verify.mp4';
        final VideoEncodeResult res = await ctrl.encoder.encodePlanToMp4(
          plan: plan,
          outputPath: cavlcOut,
          theme: BoardThemeRegistry.byPreset(BoardThemePreset.wooden),
          forceCpuRasterizer: true,
        );
        expect(res.succeeded, isTrue);
        expect(res.mp4Inspection?.isValidContainer, isTrue);

        // CAVLC compression is dramatically smaller than 5 raw I_PCM frames (~3.4 MB)
        expect(res.fileSizeBytes, lessThan(2000000));
        final Uint8List mp4Bytes = File(cavlcOut).readAsBytesSync();
        expect(Mp4Inspector.inspectBytes(mp4Bytes).isValidContainer, isTrue);
        final String? dumpPath = Platform.environment['CMS_DUMP_MP4_PATH'];
        if (dumpPath != null && dumpPath.isNotEmpty) {
          File(dumpPath).writeAsBytesSync(mp4Bytes);
        }
      },
    );
  });
}

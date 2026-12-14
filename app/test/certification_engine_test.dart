import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/curriculum/certificate_exporter.dart';
import 'package:chess_mastery_studio/src/curriculum/certification_panel.dart';
import 'package:chess_mastery_studio/src/curriculum/curriculum_models.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/storage/studio_database.dart';
import 'package:chess_mastery_studio/src/ui/studio_shell.dart';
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
  late StudioBridge bridge;

  setUpAll(() async {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
    await bridge.ensureInitialized();
  });

  group('Subphase 15.1.1 Mastery Certification Engine (Rust FFI + UI)', () {
    test(
      'returns all 6 tiers with compiled exams, grades honestly, and exports SVG + printable HTML',
      () async {
        final CertificationOverviewReportDto initial =
            await bridge.getCertificationOverview(
          completedModuleIds: const <String>['t1_movement_01', 't2_checkmates_01'],
        );
        expect(initial.totalTiers, 6);
        expect(initial.certifiedCount, 0);
        expect(
          initial.tiers.map((t) => t.tier).toList(),
          MasteryTierDto.values,
        );
        final CertificationTierSummaryDto beginner = initial.tiers.first;
        expect(beginner.passThresholdPct, 75);
        expect(beginner.maxHintsAllowed, 3);
        expect(beginner.examItems.length, greaterThanOrEqualTo(3));

        // 1. Failing attempt below threshold produces no certificate.
        final List<CertificationItemAttemptDto> lowAttempts = beginner.examItems
            .map(
              (CertificationExamItemRefDto item) => CertificationItemAttemptDto(
                moduleId: item.moduleId,
                attempt: ItemAttemptSummaryDto(
                  itemId: item.itemId,
                  completed: true,
                  accuracyPct: 50,
                  hintsUsed: 0,
                ),
              ),
            )
            .toList(growable: false);
        final CertificationExamOutcomeDto failOutcome =
            await bridge.evaluateCertificationExam(
          tier: MasteryTierDto.beginner,
          learnerName: 'Test Scholar',
          completedModuleIds: const <String>['t2_checkmates_01'],
          issuedAtEpochMs: 1765600000000,
          attempts: lowAttempts,
        );
        expect(failOutcome.passed, isFalse);
        expect(failOutcome.certificate, isNull);

        // 2. Passing attempt issues verified signed SVG + Markdown certificate & persists across SQLite + WebStore.
        final List<CertificationItemAttemptDto> passAttempts = beginner.examItems
            .map(
              (CertificationExamItemRefDto item) => CertificationItemAttemptDto(
                moduleId: item.moduleId,
                attempt: ItemAttemptSummaryDto(
                  itemId: item.itemId,
                  completed: true,
                  accuracyPct: 100,
                  hintsUsed: 0,
                ),
              ),
            )
            .toList(growable: false);
        final CertificationExamOutcomeDto passOutcome =
            await bridge.evaluateCertificationExam(
          tier: MasteryTierDto.beginner,
          learnerName: 'Daya <Master>',
          completedModuleIds: beginner.requiredModuleIds,
          issuedAtEpochMs: 1765600005000,
          attempts: passAttempts,
        );
        expect(passOutcome.passed, isTrue);
        expect(passOutcome.scorePct, 100);
        final MasteryCertificateDto cert = passOutcome.certificate!;
        expect(cert.certificateId, startsWith('CMS-CERT-BEGINNER-'));
        expect(cert.certificateSvg, contains('Daya &lt;Master&gt;'));
        expect(cert.verificationDigest, hasLength(16));

        // 3. Persist in both SQLite and WebStoreBackend.
        final StudioDatabase sqliteDb = StudioDatabase.inMemory();
        await sqliteDb.saveMasteryCertificates(<MasteryCertificateDto>[cert]);
        final List<MasteryCertificateDto> loadedSqlite =
            await sqliteDb.loadMasteryCertificates();
        expect(loadedSqlite, hasLength(1));
        expect(loadedSqlite.first.certificateId, cert.certificateId);
        await sqliteDb.close();

        final StudioDatabase webDb = StudioDatabase.inMemoryWebStore();
        await webDb.saveMasteryCertificates(<MasteryCertificateDto>[cert]);
        final List<MasteryCertificateDto> loadedWeb =
            await webDb.loadMasteryCertificates();
        expect(loadedWeb, hasLength(1));
        expect(loadedWeb.first.verificationDigest, cert.verificationDigest);
        await webDb.close();

        // 4. Export printable SVG and HTML artifacts to disk cleanly.
        final Directory tmpDir = Directory.systemTemp.createTempSync('cms_cert_');
        addTearDown(() {
          try {
            if (tmpDir.existsSync()) {
              tmpDir.deleteSync(recursive: true);
            }
          } catch (_) {}
        });
        final String svgStatus = await exportCertificateArtifact(
          cert,
          format: 'svg',
          customDirectory: tmpDir.path,
        );
        final String htmlStatus = await exportCertificateArtifact(
          cert,
          format: 'html',
          customDirectory: tmpDir.path,
        );
        expect(svgStatus, contains('.svg'));
        expect(htmlStatus, contains('.html'));
        final File svgFile = File(
          '${tmpDir.path}${Platform.pathSeparator}${cert.certificateId}.svg',
        );
        final File htmlFile = File(
          '${tmpDir.path}${Platform.pathSeparator}${cert.certificateId}.html',
        );
        expect(svgFile.existsSync(), isTrue);
        expect(htmlFile.existsSync(), isTrue);
        expect(svgFile.readAsStringSync(), contains('<svg'));
        expect(htmlFile.readAsStringSync(), contains('window.print()'));
      },
    );

    testWidgets(
      'CertificationPanel completes live Beginner exam through Rust ExerciseSession and exports SVG/HTML',
      (WidgetTester tester) async {
        final Directory tmpDir = Directory.systemTemp.createTempSync('cms_cert_ui_');
        addTearDown(() {
          try {
            if (tmpDir.existsSync()) {
              tmpDir.deleteSync(recursive: true);
            }
          } catch (_) {}
        });

        final StudioDatabase db = StudioDatabase.inMemory();
        addTearDown(db.close);

        LessonBoardPresentation? latestPresentation;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CertificationPanel(
                  bridge: bridge,
                  theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
                  completedModuleIds: const <String>['t2_checkmates_01'],
                  database: db,
                  exportDirectoryPath: tmpDir.path,
                  onPresentationChanged: (LessonBoardPresentation? p) {
                    latestPresentation = p;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        for (final MasteryTierDto tier in MasteryTierDto.values) {
          expect(
            find.byKey(ValueKey<String>('cert_tier_card_${tier.wireName}')),
            findsOneWidget,
          );
        }

        await tester.enterText(
          find.byKey(const ValueKey<String>('cert_learner_name_field')),
          'Ada Lovelace',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('cert_start_beginner')),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('cert_exam_active_card')),
          findsOneWidget,
        );

        // Solve each Beginner challenge sequentially via live Rust ExerciseSession.
        final Map<String, (String, String)> solutionByFenPrefix =
            <String, (String, String)>{
          '3q2k1/8/8/8/8/8/8/3RK3': ('d1', 'd8'),
          'r3k3/8/8/3N4/8/8/8/4K3': ('d5', 'c7'),
          'r2k4/2N5/8/8/8/8/8/4K3': ('c7', 'a8'),
          'r3k3/2N5/8/8/8/8/8/4K3': ('c7', 'a8'),
          'r7/2N1k3/8/8/8/8/8/4K3': ('c7', 'a8'),
          '4k3/8/8/3n4/4P3/8/8/4K3': ('e4', 'd5'),
          '4k3/1R6/8/8/8/8/R7/4K3': ('a2', 'a8'),
          'k7/5Q2/1K6/8/8/8/8/8': ('f7', 'b7'),
          '4k3/5pp1/8/1b6/8/8/4R3/6K1': ('b5', 'e2'),
          '4k3/8/8/2pP4/8/8/8/4K3': ('d5', 'c6'),
        };

        int safety = 0;
        while (find
                .byKey(const ValueKey<String>('cert_exam_active_card'))
                .evaluate()
                .isNotEmpty &&
            safety < 12) {
          safety++;
          final LessonBoardPresentation? current = latestPresentation;
          expect(current, isNotNull);
          expect(current!.onExerciseMove, isNotNull);
          final String fen = current.snapshot.fen;
          final MapEntry<String, (String, String)> matched =
              solutionByFenPrefix.entries.firstWhere(
            (MapEntry<String, (String, String)> e) => fen.startsWith(e.key),
            orElse: () => throw StateError('Unmapped exam FEN: $fen'),
          );
          await tester.runAsync(() async {
            await current.onExerciseMove!(matched.value.$1, matched.value.$2);
            await Future<void>.delayed(const Duration(milliseconds: 80));
          });
          await tester.pumpAndSettle();
        }

        expect(
          find.byKey(const ValueKey<String>('cert_exam_outcome_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('Beginner Certification PASSED'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('cert_seal_card_beginner')),
          findsOneWidget,
        );
        expect(find.textContaining('Ada Lovelace'), findsWidgets);

        final Finder exportSvgBtn = find.byKey(
          const ValueKey<String>('cert_export_svg_beginner'),
        );
        await tester.ensureVisible(exportSvgBtn);
        await tester.runAsync(() async {
          await tester.tap(exportSvgBtn);
          await Future<void>.delayed(const Duration(milliseconds: 120));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('cert_export_feedback')),
          findsOneWidget,
        );
        expect(find.textContaining('.svg'), findsWidgets);
        late final List<MasteryCertificateDto> saved;
        await tester.runAsync(() async {
          saved = await db.loadMasteryCertificates();
        });
        expect(saved, hasLength(1));
        expect(saved.first.learnerName, 'Ada Lovelace');
      },
    );

    testWidgets(
      'StudioShell Academy hosts Certificates tab cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final GameSessionController session = GameSessionController(bridge: bridge);
        await tester.runAsync(() => session.initialize());

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              initialTheme: BoardThemePreset.classic,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('inspector_tab_learn')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        final Finder certTab = find.byKey(
          const ValueKey<String>('learn_mode_certification'),
        );
        expect(certTab, findsOneWidget);
        await tester.ensureVisible(certTab);
        await tester.runAsync(() async {
          await tester.tap(certTab);
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('certification_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('cert_tier_card_grandmaster')),
          findsOneWidget,
        );

        await tester.runAsync(() async {
          session.dispose();
        });
      },
    );
  });
}

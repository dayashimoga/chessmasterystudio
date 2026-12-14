import 'dart:async';

import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../storage/studio_database.dart';
import 'certificate_exporter.dart';
import 'curriculum_models.dart';

/// Interactive 6-Tier Mastery Certification Console (`Beginner` -> `Grandmaster`,
/// `ROADMAP.md` Subphase 15.1.1).
class CertificationPanel extends StatefulWidget {
  const CertificationPanel({
    super.key,
    required this.bridge,
    required this.theme,
    required this.completedModuleIds,
    required this.onPresentationChanged,
    this.database,
    this.exportDirectoryPath,
  });

  final StudioBridge? bridge;
  final StudioBoardTheme theme;
  final List<String> completedModuleIds;
  final ValueChanged<LessonBoardPresentation?> onPresentationChanged;
  final StudioDatabase? database;
  final String? exportDirectoryPath;

  @override
  State<CertificationPanel> createState() => _CertificationPanelState();
}

class _CertificationPanelState extends State<CertificationPanel> {
  final TextEditingController _nameController = TextEditingController(
    text: 'Chess Mastery Scholar',
  );
  List<MasteryCertificateDto> _earnedCertificates =
      const <MasteryCertificateDto>[];
  CertificationOverviewReportDto? _overview;
  bool _loading = false;
  String? _error;
  String? _exportFeedback;

  // Active tier assessment session state
  CertificationTierSummaryDto? _activeTier;
  int _examIndex = 0;
  int _examHintsUsedTotal = 0;
  ExerciseStateDto? _activeExercise;
  CommittedTransitionDto? _exerciseTransition;
  final List<CertificationItemAttemptDto> _examAttempts =
      <CertificationItemAttemptDto>[];
  CertificationExamOutcomeDto? _lastOutcome;
  bool _examBusy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCertificatesAndOverview());
  }

  @override
  void didUpdateWidget(covariant CertificationPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.completedModuleIds.length !=
        widget.completedModuleIds.length) {
      unawaited(_refreshOverviewOnly());
    }
  }

  @override
  void dispose() {
    _disposeActiveExerciseQuietly();
    _nameController.dispose();
    super.dispose();
  }

  void _disposeActiveExerciseQuietly() {
    final ExerciseStateDto? ex = _activeExercise;
    final StudioBridge? bridge = widget.bridge;
    _activeExercise = null;
    _exerciseTransition = null;
    if (ex != null && bridge != null) {
      bridge.destroyExercise(ex.exerciseId).ignore();
    }
  }

  Future<void> _loadCertificatesAndOverview() async {
    final StudioBridge? bridge = widget.bridge;
    if (bridge == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      List<MasteryCertificateDto> loadedCerts = const <MasteryCertificateDto>[];
      final StudioDatabase? db = widget.database;
      if (db != null) {
        loadedCerts = await db.loadMasteryCertificates();
      }
      final CertificationOverviewReportDto report =
          await bridge.getCertificationOverview(
        completedModuleIds: widget.completedModuleIds,
        earnedCertificates: loadedCerts,
      );
      if (!mounted) return;
      setState(() {
        _earnedCertificates = loadedCerts;
        _overview = report;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load Mastery Certifications: $e';
        _loading = false;
      });
    }
  }

  Future<void> _refreshOverviewOnly() async {
    final StudioBridge? bridge = widget.bridge;
    if (bridge == null) return;
    try {
      final CertificationOverviewReportDto report =
          await bridge.getCertificationOverview(
        completedModuleIds: widget.completedModuleIds,
        earnedCertificates: _earnedCertificates,
      );
      if (!mounted) return;
      setState(() => _overview = report);
    } catch (_) {}
  }

  Future<void> _startTierExam(CertificationTierSummaryDto tier) async {
    final StudioBridge? bridge = widget.bridge;
    if (bridge == null || tier.examItems.isEmpty || _examBusy) return;
    _disposeActiveExerciseQuietly();
    setState(() {
      _activeTier = tier;
      _examIndex = 0;
      _examHintsUsedTotal = 0;
      _examAttempts.clear();
      _lastOutcome = null;
      _error = null;
      _examBusy = true;
    });
    await _loadExamItemAt(0);
  }

  Future<void> _loadExamItemAt(int index) async {
    final StudioBridge? bridge = widget.bridge;
    final CertificationTierSummaryDto? tier = _activeTier;
    if (bridge == null || tier == null || index >= tier.examItems.length) {
      return;
    }
    _disposeActiveExerciseQuietly();
    final CertificationExamItemRefDto item = tier.examItems[index];
    try {
      final ExerciseStateDto ex = await bridge.startExercise(
        item.moduleId,
        item.itemId,
      );
      if (!mounted) {
        bridge.destroyExercise(ex.exerciseId).ignore();
        return;
      }
      setState(() {
        _examIndex = index;
        _activeExercise = ex;
        _exerciseTransition = null;
        _examBusy = false;
      });
      _emitExamBoard();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to start exam challenge ${item.itemId}: $e';
        _examBusy = false;
      });
    }
  }

  void _emitExamBoard() {
    final ExerciseStateDto? ex = _activeExercise;
    if (ex == null) return;
    widget.onPresentationChanged(
      LessonBoardPresentation(
        snapshot: ex.snapshot,
        transition: _exerciseTransition,
        highlights: ex.hintHighlights.toSet(),
        legalMoves: ex.completed ? const <LegalMoveDto>[] : ex.legalMoves,
        onExerciseMove: ex.completed ? null : _submitExamMove,
      ),
    );
  }

  Future<void> _submitExamMove(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    final StudioBridge? bridge = widget.bridge;
    final ExerciseStateDto? ex = _activeExercise;
    final CertificationTierSummaryDto? tier = _activeTier;
    if (bridge == null || ex == null || tier == null || _examBusy) return;

    setState(() => _examBusy = true);
    try {
      final ExerciseMoveResultDto res = await bridge.submitExerciseMove(
        ex.exerciseId,
        from,
        to,
        promotion: promotion,
      );
      if (!mounted) return;
      setState(() {
        _activeExercise = res.state;
        _exerciseTransition =
            res.opponentReplyTransition ?? res.learnerTransition;
      });
      _emitExamBoard();

      if (res.state.completed) {
        final CertificationExamItemRefDto itemRef = tier.examItems[_examIndex];
        _examAttempts.add(
          CertificationItemAttemptDto(
            moduleId: itemRef.moduleId,
            attempt: ItemAttemptSummaryDto(
              itemId: res.state.itemId,
              completed: res.state.completed,
              accuracyPct: res.state.accuracyPct,
              hintsUsed: res.state.hintsRevealed.length,
            ),
          ),
        );
        if (_examIndex + 1 < tier.examItems.length) {
          await _loadExamItemAt(_examIndex + 1);
          return;
        }
        await _finalizeExam(tier);
        return;
      }
      if (mounted) {
        setState(() => _examBusy = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Exam move check failed: $e';
        _examBusy = false;
      });
    }
  }

  Future<void> _requestExamHint() async {
    final StudioBridge? bridge = widget.bridge;
    final ExerciseStateDto? ex = _activeExercise;
    final CertificationTierSummaryDto? tier = _activeTier;
    if (bridge == null || ex == null || tier == null || _examBusy) return;
    if (_examHintsUsedTotal >= tier.maxHintsAllowed) return;
    setState(() => _examBusy = true);
    try {
      final ExerciseStateDto next = await bridge.requestExerciseHint(
        ex.exerciseId,
      );
      if (!mounted) return;
      setState(() {
        _activeExercise = next;
        _examHintsUsedTotal++;
        _examBusy = false;
      });
      _emitExamBoard();
    } catch (_) {
      if (mounted) {
        setState(() => _examBusy = false);
      }
    }
  }

  Future<void> _finalizeExam(CertificationTierSummaryDto tier) async {
    final StudioBridge? bridge = widget.bridge;
    if (bridge == null) return;
    _disposeActiveExerciseQuietly();
    try {
      final CertificationExamOutcomeDto outcome =
          await bridge.evaluateCertificationExam(
        tier: tier.tier,
        learnerName: _nameController.text.trim(),
        completedModuleIds: widget.completedModuleIds,
        issuedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
        attempts: List<CertificationItemAttemptDto>.of(_examAttempts),
      );
      if (!mounted) return;

      List<MasteryCertificateDto> nextCerts =
          List<MasteryCertificateDto>.of(_earnedCertificates);
      if (outcome.certificate != null) {
        nextCerts.removeWhere(
          (MasteryCertificateDto c) => c.tier == outcome.tier,
        );
        nextCerts.add(outcome.certificate!);
        final StudioDatabase? db = widget.database;
        if (db != null) {
          try {
            await db.saveMasteryCertificates(nextCerts);
          } catch (_) {}
        }
      }

      final CertificationOverviewReportDto updatedOverview =
          await bridge.getCertificationOverview(
        completedModuleIds: widget.completedModuleIds,
        earnedCertificates: nextCerts,
      );
      if (!mounted) return;
      setState(() {
        _activeTier = null;
        _examBusy = false;
        _lastOutcome = outcome;
        _earnedCertificates = nextCerts;
        _overview = updatedOverview;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _activeTier = null;
        _examBusy = false;
        _error = 'Failed to grade certification exam: $e';
      });
    }
  }

  void _cancelExam() {
    _disposeActiveExerciseQuietly();
    setState(() {
      _activeTier = null;
      _examIndex = 0;
      _examHintsUsedTotal = 0;
      _examAttempts.clear();
      _examBusy = false;
    });
    widget.onPresentationChanged(null);
  }

  Future<void> _exportCertificate(
    MasteryCertificateDto cert,
    String format,
  ) async {
    try {
      final String msg = await exportCertificateArtifact(
        cert,
        format: format,
        customDirectory: widget.exportDirectoryPath,
      );
      if (!mounted) return;
      setState(() => _exportFeedback = msg);
    } catch (e) {
      if (!mounted) return;
      setState(() => _exportFeedback = 'Export failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final CertificationOverviewReportDto? overview = _overview;
    final CertificationTierSummaryDto? activeTier = _activeTier;
    final ExerciseStateDto? activeExercise = _activeExercise;

    return Container(
      key: const ValueKey<String>('certification_panel'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.workspaceBackground.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.theme.previewBorder.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.workspace_premium_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  overview == null
                      ? 'Mastery Certifications'
                      : 'Mastery Certifications · ${overview.certifiedCount}/${overview.totalTiers} Earned',
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_loading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('cert_learner_name_field'),
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Learner Name (Printed on Certificate)',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            style: TextStyle(color: widget.theme.panelText, fontSize: 12),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: widget.theme.checkRing, fontSize: 12),
            ),
          ],
          if (_lastOutcome != null) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              key: const ValueKey<String>('cert_exam_outcome_banner'),
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (_lastOutcome!.passed
                        ? Colors.green
                        : widget.theme.checkRing)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: _lastOutcome!.passed
                      ? Colors.green
                      : widget.theme.checkRing,
                ),
              ),
              child: Text(
                _lastOutcome!.summary,
                style: TextStyle(
                  color: widget.theme.panelText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (_exportFeedback != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              _exportFeedback!,
              key: const ValueKey<String>('cert_export_feedback'),
              style: TextStyle(
                color: widget.theme.previewBorder,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (activeTier != null && activeExercise != null) ...<Widget>[
            const SizedBox(height: 10),
            _buildActiveExamCard(activeTier, activeExercise),
          ],
          const SizedBox(height: 10),
          if (overview != null)
            for (final CertificationTierSummaryDto tier in overview.tiers)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildTierCard(tier),
              ),
        ],
      ),
    );
  }

  Widget _buildActiveExamCard(
    CertificationTierSummaryDto tier,
    ExerciseStateDto ex,
  ) {
    final int hintsLeft =
        (tier.maxHintsAllowed - _examHintsUsedTotal).clamp(0, 99);
    final CertificationExamItemRefDto itemRef = tier.examItems[_examIndex];
    return Container(
      key: const ValueKey<String>('cert_exam_active_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.previewBorder.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: widget.theme.previewBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${tier.title} Exam · Challenge ${_examIndex + 1}/${tier.examItems.length}',
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey<String>('cert_exam_cancel_button'),
                onPressed: _cancelExam,
                child: const Text('Exit Exam', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          Text(
            '${itemRef.moduleTitle} (${itemRef.goal ?? "solve"}) · Accuracy: ${ex.accuracyPct}% · Hints left: $hintsLeft',
            style: TextStyle(
              color: widget.theme.panelText.withValues(alpha: 0.85),
              fontSize: 11.5,
            ),
          ),
          if (ex.lastFeedback != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              ex.lastFeedback!,
              style: TextStyle(color: widget.theme.panelText, fontSize: 12),
            ),
          ],
          if (ex.lastDiagnosis != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              ex.lastDiagnosis!,
              style: TextStyle(color: widget.theme.checkRing, fontSize: 11.5),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: <Widget>[
              OutlinedButton.icon(
                key: const ValueKey<String>('cert_exam_hint_button'),
                onPressed: (_examBusy || hintsLeft <= 0)
                    ? null
                    : _requestExamHint,
                icon: const Icon(Icons.lightbulb_outline, size: 14),
                label: Text('Use Hint ($hintsLeft left)'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTierCard(CertificationTierSummaryDto tier) {
    final MasteryCertificateDto? cert = tier.certificate;
    return Container(
      key: ValueKey<String>('cert_tier_card_${tier.tier.wireName}'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.workspaceBackground.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: tier.certified
              ? Colors.green.withValues(alpha: 0.65)
              : widget.theme.previewBorder.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                tier.certified
                    ? Icons.verified_rounded
                    : Icons.military_tech_outlined,
                size: 16,
                color: tier.certified ? Colors.green : widget.theme.previewBorder,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${tier.title} (${tier.curriculumTierRange})',
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                tier.certified
                    ? 'Certified · ${tier.bestScorePct}%'
                    : 'Pass >= ${tier.passThresholdPct}%',
                style: TextStyle(
                  color: tier.certified
                      ? Colors.green
                      : widget.theme.panelText.withValues(alpha: 0.8),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${tier.subtitle} · Modules: ${tier.completedModulesCount}/${tier.totalModulesCount} (${tier.curriculumProgressPct}%) · Max hints: ${tier.maxHintsAllowed}',
            style: TextStyle(
              color: widget.theme.panelText.withValues(alpha: 0.78),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              FilledButton.tonalIcon(
                key: ValueKey<String>('cert_start_${tier.tier.wireName}'),
                onPressed: (_examBusy || tier.examItems.isEmpty)
                    ? null
                    : () => _startTierExam(tier),
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: Text(
                  tier.certified
                      ? 'Retake Exam (${tier.examItems.length})'
                      : 'Take Exam (${tier.examItems.length} drills)',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
              if (cert != null) ...<Widget>[
                OutlinedButton.icon(
                  key: ValueKey<String>(
                    'cert_export_svg_${tier.tier.wireName}',
                  ),
                  onPressed: () => _exportCertificate(cert, 'svg'),
                  icon: const Icon(Icons.download_outlined, size: 15),
                  label: const Text('Export SVG', style: TextStyle(fontSize: 11)),
                ),
                OutlinedButton.icon(
                  key: ValueKey<String>(
                    'cert_export_html_${tier.tier.wireName}',
                  ),
                  onPressed: () => _exportCertificate(cert, 'html'),
                  icon: const Icon(Icons.print_outlined, size: 15),
                  label: const Text(
                    'Printable HTML',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ],
          ),
          if (cert != null) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              key: ValueKey<String>('cert_seal_card_${tier.tier.wireName}'),
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF6EC),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFB68B3A)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${cert.tierTitle} — ${cert.learnerName}',
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'ID: ${cert.certificateId} · Score: ${cert.scorePct}% · Digest: ${cert.verificationDigest}',
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 10.5,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

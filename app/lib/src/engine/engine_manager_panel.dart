import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import 'engine_controller.dart';
import 'engine_models.dart';

/// Cross-platform Engine Manager & Diagnostics panel:
/// binary/worker discovery, SHA-256 & execute-permission status, live UCI probe,
/// Threads/Hash/MultiPV/UCI_Elo controls, iOS `ADR-0002` transparency, and
/// Stockfish GPL-3.0 redistribution notice (`ROADMAP.md` Subphase 1.2.2).
class EngineManagerPanel extends StatefulWidget {
  const EngineManagerPanel({
    super.key,
    required this.controller,
    required this.theme,
    required this.onClose,
    this.onConnectedChanged,
  });

  final EngineController controller;
  final StudioBoardTheme theme;
  final VoidCallback onClose;
  final ValueChanged<bool>? onConnectedChanged;

  @override
  State<EngineManagerPanel> createState() => _EngineManagerPanelState();
}

class _EngineManagerPanelState extends State<EngineManagerPanel> {
  late TextEditingController _pathController;
  late TextEditingController _workerUrlController;
  late EngineConfigDto _draft;
  bool _busy = false;
  String? _actionBanner;

  @override
  void initState() {
    super.initState();
    _draft = widget.controller.config;
    _pathController = TextEditingController(
      text: _draft.customBinaryPath ?? '',
    );
    _workerUrlController = TextEditingController(
      text: _draft.webWorkerScriptUrl ?? '',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.controller.refreshDiagnostics();
      }
    });
  }

  @override
  void didUpdateWidget(covariant EngineManagerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _draft = widget.controller.config;
      _pathController.text = _draft.customBinaryPath ?? '';
      _workerUrlController.text = _draft.webWorkerScriptUrl ?? '';
    }
  }

  @override
  void dispose() {
    _pathController.dispose();
    _workerUrlController.dispose();
    super.dispose();
  }

  EngineConfigDto _buildDraftFromFields() {
    final String customPath = _pathController.text.trim();
    final String workerUrl = _workerUrlController.text.trim();
    return _draft.copyWith(
      customBinaryPath: customPath.isEmpty ? null : customPath,
      clearCustomBinaryPath: customPath.isEmpty,
      webWorkerScriptUrl: workerUrl.isEmpty ? null : workerUrl,
      clearWebWorkerScriptUrl: workerUrl.isEmpty,
    );
  }

  Future<void> _connectWithConfig({bool saveFirst = true}) async {
    setState(() {
      _busy = true;
      _actionBanner = null;
    });
    final EngineConfigDto next = _buildDraftFromFields();
    final bool ok = saveFirst
        ? await widget.controller.updateConfig(next, reconnect: true)
        : await widget.controller.connect();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _draft = widget.controller.config;
      _actionBanner = ok
          ? 'Connected to ${widget.controller.status.engineName ?? "UCI Engine"}.'
          : (widget.controller.unavailableReason ??
                'Unable to connect engine.');
    });
    widget.onConnectedChanged?.call(ok);
  }

  Future<void> _disconnectEngine() async {
    setState(() => _busy = true);
    await widget.controller.disconnect();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _actionBanner = 'Engine disconnected cleanly.';
    });
    widget.onConnectedChanged?.call(false);
  }

  Future<void> _repairPermissions() async {
    final String? candidate = _pathController.text.trim().isNotEmpty
        ? _pathController.text.trim()
        : widget.controller.diagnostics?.discoveredPath;
    if (candidate == null || candidate.isEmpty) {
      setState(() {
        _actionBanner =
            'No binary path configured or discovered yet to repair.';
      });
      return;
    }
    setState(() => _busy = true);
    final bool ok = await widget.controller.repairBinaryPermissions(candidate);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _actionBanner = ok
          ? 'Execute permission verified on $candidate (chmod 0755).'
          : 'Could not mark $candidate executable (check Android W^X / OS policy).';
    });
  }

  Future<void> _runProbe() async {
    setState(() {
      _busy = true;
      _actionBanner = null;
    });
    await widget.controller.updateConfig(_buildDraftFromFields());
    final EngineProbeResultDto probe = await widget.controller.runUciProbe();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _actionBanner = probe.success
          ? 'UCI Probe Passed in ${probe.elapsedMs} ms (bestmove ${probe.sampleBestMoveUci ?? "-"}).'
          : (probe.errorMessage ?? 'UCI Probe failed.');
    });
    widget.onConnectedChanged?.call(widget.controller.isAvailable);
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme theme = widget.theme;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final EngineController ctrl = widget.controller;
        final EngineStatusReportDto status = ctrl.status;
        final EngineDiscoveryReportDto? diag = ctrl.diagnostics;
        final EngineProbeResultDto? probe = ctrl.lastProbe;
        final bool available = ctrl.isAvailable;

        return Column(
          key: const ValueKey<String>('engine_manager_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Engine Manager & UCI Diagnostics',
                    style: TextStyle(
                      color: theme.panelText,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: available
                      ? Colors.green.withValues(alpha: 0.16)
                      : Colors.amber.withValues(alpha: 0.16),
                  side: BorderSide(
                    color: available ? Colors.green : Colors.amber,
                  ),
                  label: Text(
                    available
                        ? 'Online'
                        : (diag != null && !diag.subprocessSupported && !kIsWeb
                              ? 'Platform Guard'
                              : 'Offline'),
                    style: TextStyle(
                      color: theme.panelText,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey<String>('engine_manager_close_button'),
                  tooltip: 'Close Engine Manager',
                  onPressed: widget.onClose,
                  icon: Icon(Icons.close_rounded, color: theme.panelText),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              key: const ValueKey<String>('engine_manager_status_card'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.workspaceBackground,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: available
                      ? theme.previewBorder
                      : theme.panelText.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    available
                        ? (status.engineName ?? 'UCI Engine Connected')
                        : 'Engine Unavailable',
                    style: TextStyle(
                      color: theme.panelText,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  if (status.engineAuthor != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      'Author: ${status.engineAuthor} • Transport: ${status.transportLabel ?? "uci"} • WDL: ${status.supportsWdl ? "Yes" : "No"}',
                      style: TextStyle(
                        color: theme.panelText.withValues(alpha: 0.78),
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    available
                        ? 'Genuine UCI engine connected cleanly (${status.kind.name}).'
                        : (ctrl.unavailableReason ??
                              diag?.guidance ??
                              'Stockfish binary/worker not configured yet.'),
                    style: TextStyle(
                      color: theme.panelText.withValues(alpha: 0.85),
                      fontSize: 11.5,
                    ),
                  ),
                  if (diag != null) ...<Widget>[
                    const Divider(height: 14),
                    Text(
                      'Platform: ${diag.platform} (${diag.arch}) • Subprocess Allowed: ${diag.subprocessSupported ? "Yes" : "No (ADR-0002)"}',
                      style: TextStyle(
                        color: theme.panelText.withValues(alpha: 0.82),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Discovered: ${diag.discoveredPath ?? "None"} • Executable: ${diag.isExecutable ? "Yes" : "No"}',
                      style: TextStyle(
                        color: theme.panelText.withValues(alpha: 0.75),
                        fontSize: 11,
                      ),
                    ),
                    if (diag.sha256Hex != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        'SHA-256: ${diag.sha256Hex!.substring(0, 16)}...',
                        style: TextStyle(
                          color: theme.panelText.withValues(alpha: 0.72),
                          fontSize: 10.5,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  key: const ValueKey<String>('engine_manager_connect_button'),
                  onPressed: _busy ? null : () => _connectWithConfig(),
                  icon: const Icon(Icons.power_settings_new_rounded, size: 16),
                  label: Text(available ? 'Reconnect' : 'Connect Engine'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey<String>(
                    'engine_manager_disconnect_button',
                  ),
                  onPressed: (_busy || !available) ? null : _disconnectEngine,
                  icon: const Icon(Icons.link_off_rounded, size: 16),
                  label: const Text('Disconnect'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey<String>('engine_run_uci_probe_button'),
                  onPressed: (_busy || ctrl.isProbeRunning) ? null : _runProbe,
                  icon: const Icon(Icons.troubleshoot_rounded, size: 16),
                  label: Text(
                    ctrl.isProbeRunning ? 'Probing...' : 'Run Live UCI Probe',
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey<String>(
                    'engine_refresh_diagnostics_button',
                  ),
                  onPressed: _busy
                      ? null
                      : () => ctrl.refreshDiagnostics(
                          binaryPath: _pathController.text.trim(),
                        ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Refresh Diagnostics'),
                ),
                if (!kIsWeb)
                  OutlinedButton.icon(
                    key: const ValueKey<String>('engine_repair_chmod_button'),
                    onPressed: _busy ? null : _repairPermissions,
                    icon: const Icon(Icons.build_circle_outlined, size: 16),
                    label: const Text('Fix +x Permission'),
                  ),
              ],
            ),
            if (probe != null) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                key: const ValueKey<String>('engine_manager_probe_result'),
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: theme.workspaceBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: probe.success ? Colors.green : Colors.redAccent,
                  ),
                ),
                child: Text(
                  probe.success
                      ? 'Verified Live UCI Search • ${probe.engineName ?? "Engine"} • Depth ${probe.sampleDepth ?? "-"} • ${probe.sampleNodes ?? 0} nodes • ${probe.elapsedMs} ms • Best: ${probe.sampleBestMoveUci ?? "-"}'
                      : 'Probe Failed (${probe.elapsedMs} ms): ${probe.errorMessage ?? "Unknown error"}',
                  style: TextStyle(color: theme.panelText, fontSize: 11.5),
                ),
              ),
            ],
            if (_actionBanner != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _actionBanner!,
                key: const ValueKey<String>('engine_manager_action_banner'),
                style: TextStyle(
                  color: theme.previewBorder,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              kIsWeb
                  ? 'WebWorker Stockfish Bundle URL'
                  : 'Custom Stockfish Binary Path (Optional Override)',
              style: TextStyle(
                color: theme.panelText,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: ValueKey<String>(
                kIsWeb
                    ? 'engine_worker_url_field'
                    : 'engine_custom_path_field',
              ),
              controller: kIsWeb ? _workerUrlController : _pathController,
              style: TextStyle(color: theme.panelText, fontSize: 12),
              decoration: InputDecoration(
                isDense: true,
                border: const OutlineInputBorder(),
                hintText: kIsWeb
                    ? 'Auto-detects Stockfish 19 WASM (blank = zero-config)'
                    : 'Auto-discovers nativeLibraryDir / PATH if blank',
                hintStyle: TextStyle(
                  color: theme.panelText.withValues(alpha: 0.5),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'UCI Resources & Calibrated Strength',
              style: TextStyle(
                color: theme.panelText,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: const ValueKey<String>('engine_threads_dropdown'),
                    isExpanded: true,
                    initialValue: _draft.threads,
                    decoration: const InputDecoration(
                      labelText: 'Threads',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const <int>[1, 2, 4, 6, 8]
                        .map(
                          (int v) => DropdownMenuItem<int>(
                            value: v,
                            child: Text('$v', style: const TextStyle(fontSize: 12)),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (int? v) {
                      if (v != null) {
                        setState(() => _draft = _draft.copyWith(threads: v));
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: const ValueKey<String>('engine_hash_dropdown'),
                    isExpanded: true,
                    initialValue: _draft.hashMb,
                    decoration: const InputDecoration(
                      labelText: 'Hash (MB)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const <int>[16, 32, 64, 128, 256, 512]
                        .map(
                          (int v) => DropdownMenuItem<int>(
                            value: v,
                            child: Text(
                              '$v MB',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (int? v) {
                      if (v != null) {
                        setState(() => _draft = _draft.copyWith(hashMb: v));
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              key: const ValueKey<String>('engine_multipv_dropdown'),
              isExpanded: true,
              initialValue: _draft.multiPv,
              decoration: const InputDecoration(
                labelText: 'Multi-PV Candidate Lines',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: const <int>[1, 2, 3, 4, 5]
                  .map(
                    (int v) => DropdownMenuItem<int>(
                      value: v,
                      child: Text('$v', style: const TextStyle(fontSize: 12)),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (int? v) {
                if (v != null) {
                  setState(() => _draft = _draft.copyWith(multiPv: v));
                }
              },
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              key: const ValueKey<String>('engine_show_wdl_switch'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'Request UCI_ShowWDL Probabilities',
                style: TextStyle(color: theme.panelText, fontSize: 12),
              ),
              value: _draft.showWdl,
              onChanged: (bool v) =>
                  setState(() => _draft = _draft.copyWith(showWdl: v)),
            ),
            SwitchListTile.adaptive(
              key: const ValueKey<String>('engine_limit_strength_switch'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'Limit Analysis Strength (UCI_Elo / Skill Level)',
                style: TextStyle(color: theme.panelText, fontSize: 12),
              ),
              value: _draft.limitStrength,
              onChanged: (bool v) =>
                  setState(() => _draft = _draft.copyWith(limitStrength: v)),
            ),
            if (_draft.limitStrength) ...<Widget>[
              Text(
                'UCI_Elo: ${_draft.uciElo} • Skill Level: ${_draft.skillLevel}',
                style: TextStyle(color: theme.panelText, fontSize: 11.5),
              ),
              Slider(
                key: const ValueKey<String>('engine_uci_elo_slider'),
                min: 1320,
                max: 3190,
                divisions: 37,
                label: '${_draft.uciElo}',
                value: _draft.uciElo.toDouble(),
                onChanged: (double v) =>
                    setState(() => _draft = _draft.copyWith(uciElo: v.round())),
              ),
              Slider(
                key: const ValueKey<String>('engine_skill_level_slider'),
                min: 0,
                max: 20,
                divisions: 20,
                label: '${_draft.skillLevel}',
                value: _draft.skillLevel.toDouble(),
                onChanged: (double v) => setState(
                  () => _draft = _draft.copyWith(skillLevel: v.round()),
                ),
              ),
            ],
            const SizedBox(height: 6),
            FilledButton.tonalIcon(
              key: const ValueKey<String>('engine_apply_settings_button'),
              onPressed: _busy ? null : () => _connectWithConfig(saveFirst: true),
              icon: const Icon(Icons.save_rounded, size: 16),
              label: const Text('Save & Apply Engine Config'),
            ),
            const SizedBox(height: 14),
            Container(
              key: const ValueKey<String>('engine_gpl_notice_card'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.workspaceBackground,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: theme.panelText.withValues(alpha: 0.2),
                ),
              ),
              child: Text(
                'Stockfish Licensing & ADR-0002 Isolation Notice: Stockfish is licensed under GPL-3.0-only and executes strictly out-of-process over stdin/stdout UCI or isolated WebWorker messaging. Zero GPL code is linked into chess_core, studio_ffi, or the Flutter UI. Upstream source (sf_17.1): https://github.com/official-stockfish/Stockfish/tree/sf_17.1',
                style: TextStyle(
                  color: theme.panelText.withValues(alpha: 0.8),
                  fontSize: 11,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import 'storage_sync_controller.dart';

/// Stage 11.1 Local-First SQLite (`drift`), Backup/Export & Optional
/// Self-Hostable Sync Diagnostics & Management Panel (`FR-09`).
class StorageSyncPanel extends StatefulWidget {
  const StorageSyncPanel({
    super.key,
    required this.controller,
    required this.theme,
    this.onClose,
  });

  final StorageSyncController controller;
  final StudioBoardTheme theme;
  final VoidCallback? onClose;

  @override
  State<StorageSyncPanel> createState() => _StorageSyncPanelState();
}

class _StorageSyncPanelState extends State<StorageSyncPanel> {
  late final TextEditingController _backupJsonController;
  late final TextEditingController _syncUrlController;

  @override
  void initState() {
    super.initState();
    _backupJsonController = TextEditingController(
      text: widget.controller.lastExportedBundleJson ?? '',
    );
    _syncUrlController = TextEditingController(
      text: widget.controller.settings.syncEndpointUrl ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant StorageSyncPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String? savedUrl = widget.controller.settings.syncEndpointUrl;
    if (savedUrl != null && _syncUrlController.text.isEmpty) {
      _syncUrlController.text = savedUrl;
    }
  }

  @override
  void dispose() {
    _backupJsonController.dispose();
    _syncUrlController.dispose();
    super.dispose();
  }

  Future<void> _handleExport() async {
    final String? jsonStr = await widget.controller.exportBackupBundle();
    if (jsonStr != null && mounted) {
      setState(() {
        _backupJsonController.text = jsonStr;
      });
    }
  }

  Future<void> _handleImport() async {
    await widget.controller.importAndMergeBackup(_backupJsonController.text);
  }

  Future<void> _handleSyncNow() async {
    await widget.controller.syncWithSelfHostedEndpoint(
      rawEndpointUrl: _syncUrlController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme theme = widget.theme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color mutedText = theme.panelText.withValues(alpha: 0.72);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, _) {
        final String? err = widget.controller.errorMessage;
        final String? status = widget.controller.statusMessage;
        final Map<String, int> counts = widget.controller.tableCounts;

        return Column(
          key: const ValueKey<String>('storage_sync_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Offline SQLite, Backup & Sync',
                    style: TextStyle(
                      color: theme.panelText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.controller.isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                if (widget.onClose != null)
                  IconButton(
                    key: const ValueKey<String>('storage_panel_close_button'),
                    onPressed: widget.onClose,
                    icon: Icon(Icons.close, color: mutedText),
                    tooltip: 'Close Storage & Sync',
                  ),
              ],
            ),
            if (err != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey<String>('storage_error_banner'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
                ),
                child: Text(
                  err,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ),
            ] else if (status != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey<String>('storage_status_banner'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status,
                  style: TextStyle(color: theme.panelText, fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              key: const ValueKey<String>('storage_integrity_card'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.panelSurface.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: mutedText.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'SQLite Integrity: ${widget.controller.integrityStatus}',
                          style: TextStyle(
                            color: theme.panelText,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey<String>('storage_refresh_button'),
                        onPressed: () =>
                            unawaited(widget.controller.refreshDiagnostics()),
                        child: const Text('Verify DB'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'FSRS Cards: ${counts['fsrs_cards'] ?? 0}  •  '
                    'Telemetry: ${counts['telemetry_events'] ?? 0}  •  '
                    'Notes: ${counts['study_notes'] ?? 0}\n'
                    'Repertoires: ${counts['custom_repertoires'] ?? 0}  •  '
                    'Saved PGNs: ${counts['saved_pgns'] ?? 0}',
                    style: TextStyle(color: mutedText, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Versioned Checksum Backup Bundle',
              style: TextStyle(
                color: theme.panelText,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const ValueKey<String>('storage_backup_json_field'),
              controller: _backupJsonController,
              maxLines: 5,
              style: TextStyle(
                color: theme.panelText,
                fontSize: 11,
                fontFamily: 'monospace',
              ),
              decoration: const InputDecoration(
                labelText: 'Sync / Backup Bundle JSON',
                hintText: 'Click Export Backup or paste bundle JSON to verify & merge',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  key: const ValueKey<String>('storage_export_button'),
                  onPressed: _handleExport,
                  icon: const Icon(Icons.upload_file_outlined, size: 18),
                  label: const Text('Export Backup'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey<String>('storage_import_button'),
                  onPressed: _handleImport,
                  icon: const Icon(Icons.merge_type_outlined, size: 18),
                  label: const Text('Verify & Merge Backup'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Optional Self-Hosted Sync Server (HTTPS or Localhost)',
              style: TextStyle(
                color: theme.panelText,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const ValueKey<String>('storage_sync_url_field'),
              controller: _syncUrlController,
              decoration: const InputDecoration(
                labelText: 'Self-Hosted Sync URL (optional)',
                hintText: 'https://your-sync.example/api/sync',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  key: const ValueKey<String>('storage_sync_now_button'),
                  onPressed: _handleSyncNow,
                  icon: const Icon(Icons.sync_outlined, size: 18),
                  label: const Text('Sync Now'),
                ),
                TextButton.icon(
                  key: const ValueKey<String>('storage_clear_button'),
                  onPressed: () =>
                      unawaited(widget.controller.clearLocalDatabase()),
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Clear Local DB'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

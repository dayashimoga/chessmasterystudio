import 'workspace_window_stub.dart'
    if (dart.library.js_interop) 'workspace_window_web.dart' as platform;

/// Role for a single-monitor or multi-monitor detached workspace window (`Subphase 13.2.2`).
enum StudioWindowRole {
  studio,
  boardOnly,
  inspectorOnly;

  static StudioWindowRole fromQueryValue(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'board' || 'board_only' || 'boardonly' => StudioWindowRole.boardOnly,
      'inspector' || 'inspector_only' || 'inspectoronly' =>
        StudioWindowRole.inspectorOnly,
      _ => StudioWindowRole.studio,
    };
  }

  String get wireName => switch (this) {
        StudioWindowRole.studio => 'studio',
        StudioWindowRole.boardOnly => 'board',
        StudioWindowRole.inspectorOnly => 'inspector',
      };
}

/// Startup window role and optional synced initial FEN parsed from platform launch URL.
class WorkspaceWindowConfig {
  const WorkspaceWindowConfig({
    this.role = StudioWindowRole.studio,
    this.initialFen,
  });

  final StudioWindowRole role;
  final String? initialFen;
}

/// Reads initial window role/FEN when launched as a detached companion browser window.
WorkspaceWindowConfig readInitialWorkspaceWindowConfig() =>
    platform.readInitialWorkspaceWindowConfig();

/// True when the host platform supports launching a synchronized secondary browser window.
bool get supportsBrowserPopoutWindow => platform.supportsBrowserPopoutWindow;

/// Opens a secondary companion browser window synchronized via `BroadcastChannel`.
bool openBrowserCompanionWindow({
  required StudioWindowRole role,
  String? fen,
}) =>
    platform.openBrowserCompanionWindow(role: role, fen: fen);

/// Broadcasts the current active board FEN across multi-monitor studio windows.
void broadcastCompanionFen(String fen, String senderId) =>
    platform.broadcastCompanionFen(fen, senderId);

/// Subscribes to cross-window FEN synchronization updates, returning a cleanup callback.
void Function() subscribeCompanionFen(
  void Function(String fen, String senderId) onSync,
) =>
    platform.subscribeCompanionFen(onSync);

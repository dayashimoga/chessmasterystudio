import 'workspace_window_helper.dart';

WorkspaceWindowConfig readInitialWorkspaceWindowConfig() =>
    const WorkspaceWindowConfig();

bool get supportsBrowserPopoutWindow => false;

bool openBrowserCompanionWindow({
  required StudioWindowRole role,
  String? fen,
}) =>
    false;

void broadcastCompanionFen(String fen, String senderId) {}

void Function() subscribeCompanionFen(
  void Function(String fen, String senderId) onSync,
) {
  return () {};
}

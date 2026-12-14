import 'dart:convert';
import 'dart:js_interop';

import 'workspace_window_helper.dart';

@JS('chessStudioWorkspaceWindow.readConfig')
external JSString _readConfigJs();

@JS('chessStudioWorkspaceWindow.openCompanionWindow')
external bool _openCompanionWindowJs(JSString role, JSString fen);

@JS('chessStudioWorkspaceWindow.broadcastFen')
external void _broadcastFenJs(JSString fen, JSString senderId);

@JS('chessStudioWorkspaceWindow.subscribeFen')
external int _subscribeFenJs(JSFunction callback);

@JS('chessStudioWorkspaceWindow.unsubscribeFen')
external void _unsubscribeFenJs(JSNumber subscriptionId);

WorkspaceWindowConfig readInitialWorkspaceWindowConfig() {
  try {
    final String raw = _readConfigJs().toDart;
    final Map<String, dynamic> decoded =
        jsonDecode(raw) as Map<String, dynamic>;
    final String? fen = (decoded['fen'] as String?)?.trim();
    return WorkspaceWindowConfig(
      role: StudioWindowRole.fromQueryValue(decoded['view'] as String?),
      initialFen: (fen != null && fen.isNotEmpty) ? fen : null,
    );
  } catch (_) {
    return const WorkspaceWindowConfig();
  }
}

bool get supportsBrowserPopoutWindow => true;

bool openBrowserCompanionWindow({
  required StudioWindowRole role,
  String? fen,
}) {
  try {
    return _openCompanionWindowJs(role.wireName.toJS, (fen ?? '').toJS);
  } catch (_) {
    return false;
  }
}

void broadcastCompanionFen(String fen, String senderId) {
  try {
    _broadcastFenJs(fen.toJS, senderId.toJS);
  } catch (_) {}
}

void Function() subscribeCompanionFen(
  void Function(String fen, String senderId) onSync,
) {
  try {
    final JSFunction jsCb = ((JSString fenJs, JSString senderJs) {
      onSync(fenJs.toDart, senderJs.toDart);
    }).toJS;
    final int subId = _subscribeFenJs(jsCb);
    return () {
      try {
        _unsubscribeFenJs(subId.toJS);
      } catch (_) {}
    };
  } catch (_) {
    return () {};
  }
}

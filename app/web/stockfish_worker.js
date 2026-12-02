// Dedicated WebWorker hosting GPLv3 Stockfish WASM strictly behind an arm's-length
// UCI `postMessage` boundary (ADR-0002, ENGINE_INTEGRATION.md §2).
//
// Graceful offline/missing-binary behavior: if no Stockfish WASM bundle is configured,
// emits `{ type: 'unavailable', reason }` cleanly so the UI reports Engine Unavailable.

let sfModule = null;

self.onmessage = async (event) => {
  const msg = event.data;
  if (!msg || typeof msg !== 'object') return;

  if (msg.type === 'init') {
    const workerScriptUrl = msg.stockfishScriptUrl;
    if (!workerScriptUrl) {
      self.postMessage({
        type: 'unavailable',
        reason: 'Stockfish WASM worker bundle not configured.',
      });
      return;
    }

    try {
      importScripts(workerScriptUrl);
      if (typeof self.Stockfish === 'function') {
        sfModule = await self.Stockfish();
        if (sfModule && typeof sfModule.addMessageListener === 'function') {
          sfModule.addMessageListener((line) => {
            self.postMessage({ type: 'uci', line: String(line) });
          });
        }
        self.postMessage({ type: 'ready' });
      } else {
        self.postMessage({
          type: 'unavailable',
          reason: 'Loaded worker script does not expose Stockfish() factory.',
        });
      }
    } catch (err) {
      self.postMessage({
        type: 'unavailable',
        reason: `Failed to load Stockfish WASM worker: ${err && err.message ? err.message : err}`,
      });
    }
    return;
  }

  if (msg.type === 'uci' && typeof msg.command === 'string') {
    if (!sfModule || typeof sfModule.postMessage !== 'function') {
      self.postMessage({
        type: 'unavailable',
        reason: 'Stockfish WASM instance is not initialized.',
      });
      return;
    }
    sfModule.postMessage(msg.command);
  }
};

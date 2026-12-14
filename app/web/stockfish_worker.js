// Dedicated compatibility WebWorker hosting GPLv3 Stockfish WASM strictly behind
// an arm's-length UCI `postMessage` boundary (ADR-0002, ENGINE_INTEGRATION.md §2).
//
// Auto-detects COOP/COEP (`crossOriginIsolated` + `SharedArrayBuffer`) multi-thread
// vs single-thread Stockfish 19 WASM fallback when no explicit URL is specified.

let sfModule = null;
let childWorker = null;

function resolveDefaultStockfishUrl() {
  const canMultiThread =
    globalThis.crossOriginIsolated === true &&
    typeof SharedArrayBuffer === 'function';
  return canMultiThread
    ? 'stockfish/stockfish-19-lite.js'
    : 'stockfish/stockfish-19-lite-single.js';
}

self.onmessage = async (event) => {
  const msg = event.data;
  if (!msg || typeof msg !== 'object') return;

  if (msg.type === 'init') {
    const workerScriptUrl =
      (typeof msg.stockfishScriptUrl === 'string' &&
        msg.stockfishScriptUrl.trim()) ||
      resolveDefaultStockfishUrl();

    try {
      // Modern Emscripten Stockfish.js builds run directly as self-contained Workers.
      const resolvedUrl = new URL(workerScriptUrl, self.location.href).href;
      childWorker = new Worker(resolvedUrl);
      childWorker.onmessage = (innerEv) => {
        if (typeof innerEv.data === 'string') {
          self.postMessage({ type: 'uci', line: innerEv.data });
        }
      };
      childWorker.onerror = (err) => {
        self.postMessage({
          type: 'unavailable',
          reason: `Stockfish WASM worker error (${workerScriptUrl}): ${err && err.message ? err.message : err}`,
        });
      };
      self.postMessage({ type: 'ready' });
      return;
    } catch (_) {
      // Fallback for factory-style external Stockfish() bundles via importScripts.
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
    if (childWorker) {
      childWorker.postMessage(msg.command);
      return;
    }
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

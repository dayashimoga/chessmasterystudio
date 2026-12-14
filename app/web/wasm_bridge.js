// Linear-memory WebAssembly loader & UTF-8 bridge for `studio_ffi.wasm` (ADR-0006).
(function () {
  let wasmExports = null;
  let initPromise = null;
  const encoder = new TextEncoder();
  const decoder = new TextDecoder('utf-8');

  function readResult(ptr) {
    const len = wasmExports.studio_wasm_last_len();
    const view = new Uint8Array(wasmExports.memory.buffer, ptr, len);
    const text = decoder.decode(view);
    wasmExports.studio_wasm_dealloc(ptr, len);
    return text;
  }

  function withUtf8(str, fn) {
    if (!str || str.length === 0) {
      return fn(0, 0);
    }
    const bytes = encoder.encode(str);
    const ptr = wasmExports.studio_wasm_alloc(bytes.length);
    new Uint8Array(wasmExports.memory.buffer, ptr, bytes.length).set(bytes);
    try {
      return fn(ptr, bytes.length);
    } finally {
      wasmExports.studio_wasm_dealloc(ptr, bytes.length);
    }
  }

  window.chessStudioWasm = {
    async init(wasmUrl) {
      if (wasmExports) return true;
      if (initPromise) return initPromise;
      initPromise = (async () => {
        let instance;
        if (WebAssembly.instantiateStreaming) {
          try {
            const res = await WebAssembly.instantiateStreaming(fetch(wasmUrl), {});
            instance = res.instance;
          } catch (_) {
            const resp = await fetch(wasmUrl);
            const buf = await resp.arrayBuffer();
            const res = await WebAssembly.instantiate(buf, {});
            instance = res.instance;
          }
        } else {
          const resp = await fetch(wasmUrl);
          const buf = await resp.arrayBuffer();
          const res = await WebAssembly.instantiate(buf, {});
          instance = res.instance;
        }
        wasmExports = instance.exports;
        return true;
      })();
      return initPromise;
    },

    createSession(fen) {
      return withUtf8(fen || '', (ptr, len) =>
        readResult(wasmExports.studio_wasm_create_session(ptr, len))
      );
    },

    destroySession(sidLo, sidHi) {
      return readResult(wasmExports.studio_wasm_destroy_session(sidLo >>> 0, sidHi >>> 0));
    },

    snapshot(sidLo, sidHi) {
      return readResult(wasmExports.studio_wasm_snapshot(sidLo >>> 0, sidHi >>> 0));
    },

    legalMoves(sidLo, sidHi) {
      return readResult(wasmExports.studio_wasm_legal_moves(sidLo >>> 0, sidHi >>> 0));
    },

    applyMove(sidLo, sidHi, payloadJson) {
      return withUtf8(payloadJson, (ptr, len) =>
        readResult(wasmExports.studio_wasm_apply_move(sidLo >>> 0, sidHi >>> 0, ptr, len))
      );
    },

    undo(sidLo, sidHi, epLo, epHi) {
      return readResult(
        wasmExports.studio_wasm_undo(sidLo >>> 0, sidHi >>> 0, epLo >>> 0, epHi >>> 0)
      );
    },

    redo(sidLo, sidHi, epLo, epHi, childIndex) {
      return readResult(
        wasmExports.studio_wasm_redo(
          sidLo >>> 0,
          sidHi >>> 0,
          epLo >>> 0,
          epHi >>> 0,
          childIndex >>> 0
        )
      );
    },

    jumpToNode(sidLo, sidHi, epLo, epHi, nodeId) {
      return readResult(
        wasmExports.studio_wasm_jump_to_node(
          sidLo >>> 0,
          sidHi >>> 0,
          epLo >>> 0,
          epHi >>> 0,
          nodeId >>> 0
        )
      );
    },

    previewFromSession(sidLo, sidHi, payloadJson) {
      return withUtf8(payloadJson, (ptr, len) =>
        readResult(
          wasmExports.studio_wasm_preview_from_session(sidLo >>> 0, sidHi >>> 0, ptr, len)
        )
      );
    },

    previewFromFen(payloadJson) {
      return withUtf8(payloadJson, (ptr, len) =>
        readResult(wasmExports.studio_wasm_preview_from_fen(ptr, len))
      );
    },

    parsePgn(pgn) {
      return withUtf8(pgn, (ptr, len) =>
        readResult(wasmExports.studio_wasm_parse_pgn(ptr, len))
      );
    },

    uciCreate(configJson, nowMs) {
      return withUtf8(configJson || '', (ptr, len) =>
        readResult(wasmExports.studio_wasm_uci_create(ptr, len, nowMs >>> 0))
      );
    },

    uciOnLine(midLo, midHi, line, nowMs) {
      return withUtf8(line || '', (ptr, len) =>
        readResult(
          wasmExports.studio_wasm_uci_on_line(
            midLo >>> 0,
            midHi >>> 0,
            ptr,
            len,
            nowMs >>> 0
          )
        )
      );
    },

    uciRequestSearch(midLo, midHi, reqJson, nowMs) {
      return withUtf8(reqJson, (ptr, len) =>
        readResult(
          wasmExports.studio_wasm_uci_request_search(
            midLo >>> 0,
            midHi >>> 0,
            ptr,
            len,
            nowMs >>> 0
          )
        )
      );
    },

    uciCancelEpoch(midLo, midHi, epLo, epHi, nowMs) {
      return readResult(
        wasmExports.studio_wasm_uci_cancel_epoch(
          midLo >>> 0,
          midHi >>> 0,
          epLo >>> 0,
          epHi >>> 0,
          nowMs >>> 0
        )
      );
    },

    uciCheckWatchdog(midLo, midHi, nowMs) {
      return readResult(
        wasmExports.studio_wasm_uci_check_watchdog(midLo >>> 0, midHi >>> 0, nowMs >>> 0)
      );
    },

    uciDestroy(midLo, midHi) {
      return readResult(wasmExports.studio_wasm_uci_destroy(midLo >>> 0, midHi >>> 0));
    },

    nullMoveFen(fen) {
      return withUtf8(fen || '', (ptr, len) =>
        readResult(wasmExports.studio_wasm_null_move_fen(ptr, len))
      );
    },

    validatePositionFen(fen) {
      return withUtf8(fen || '', (ptr, len) =>
        readResult(wasmExports.studio_wasm_validate_position(ptr, len))
      );
    },

    analyzePosition(fen) {
      return withUtf8(fen || '', (ptr, len) =>
        readResult(wasmExports.studio_wasm_analyze_position(ptr, len))
      );
    },

    getVariationTree(sidLo, sidHi) {
      return readResult(
        wasmExports.studio_wasm_get_variation_tree(sidLo >>> 0, sidHi >>> 0)
      );
    },

    promoteVariation(sidLo, sidHi, epLo, epHi, nodeId) {
      return readResult(
        wasmExports.studio_wasm_promote_variation(
          sidLo >>> 0,
          sidHi >>> 0,
          epLo >>> 0,
          epHi >>> 0,
          nodeId >>> 0
        )
      );
    },

    deleteVariation(sidLo, sidHi, epLo, epHi, nodeId) {
      return readResult(
        wasmExports.studio_wasm_delete_variation(
          sidLo >>> 0,
          sidHi >>> 0,
          epLo >>> 0,
          epHi >>> 0,
          nodeId >>> 0
        )
      );
    },

    setNodeComment(sidLo, sidHi, epLo, epHi, nodeId, payloadJson) {
      return withUtf8(payloadJson, (ptr, len) =>
        readResult(
          wasmExports.studio_wasm_set_node_comment(
            sidLo >>> 0,
            sidHi >>> 0,
            epLo >>> 0,
            epHi >>> 0,
            nodeId >>> 0,
            ptr,
            len
          )
        )
      );
    },

    setNodeNags(sidLo, sidHi, epLo, epHi, nodeId, payloadJson) {
      return withUtf8(payloadJson, (ptr, len) =>
        readResult(
          wasmExports.studio_wasm_set_node_nags(
            sidLo >>> 0,
            sidHi >>> 0,
            epLo >>> 0,
            epHi >>> 0,
            nodeId >>> 0,
            ptr,
            len
          )
        )
      );
    },

    listBuiltinCurriculum() {
      return readResult(wasmExports.studio_wasm_list_builtin_curriculum());
    },

    compileCurriculumModule(moduleJson) {
      return withUtf8(moduleJson || '', (ptr, len) =>
        readResult(
          wasmExports.studio_wasm_compile_curriculum_module(ptr, len)
        )
      );
    },

    startExercise(payloadJson) {
      return withUtf8(payloadJson, (ptr, len) =>
        readResult(wasmExports.studio_wasm_start_exercise(ptr, len))
      );
    },

    submitExerciseMove(exLo, exHi, payloadJson) {
      return withUtf8(payloadJson, (ptr, len) =>
        readResult(
          wasmExports.studio_wasm_submit_exercise_move(
            exLo >>> 0,
            exHi >>> 0,
            ptr,
            len
          )
        )
      );
    },

    requestExerciseHint(exLo, exHi, maxLimit) {
      return readResult(
        wasmExports.studio_wasm_request_exercise_hint(
          exLo >>> 0,
          exHi >>> 0,
          maxLimit | 0
        )
      );
    },

    destroyExercise(exLo, exHi) {
      return readResult(
        wasmExports.studio_wasm_destroy_exercise(exLo >>> 0, exHi >>> 0)
      );
    },

    evaluateCheckpoint(payloadJson) {
      return withUtf8(payloadJson, (ptr, len) =>
        readResult(wasmExports.studio_wasm_evaluate_checkpoint(ptr, len))
      );
    },

    getStudyAtlas(completedModulesJson) {
      return withUtf8(completedModulesJson || '[]', (ptr, len) =>
        readResult(wasmExports.studio_wasm_get_study_atlas(ptr, len))
      );
    },

    explainPosition(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_explain_position(ptr, len))
      );
    },

    diagnoseCandidateMove(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_diagnose_candidate_move(ptr, len))
      );
    },

    rankCandidateMoves(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_rank_candidate_moves(ptr, len))
      );
    },

    buildLlmCoachPrompt(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_build_llm_coach_prompt(ptr, len))
      );
    },

    evaluateGmWorkflow(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_evaluate_gm_workflow(ptr, len))
      );
    },

    selectStyleMove(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_select_style_move(ptr, len))
      );
    },
    evaluatePostGameReview(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_evaluate_post_game_review(ptr, len))
      );
    },
    getVisualizationLabs() {
      return readResult(wasmExports.studio_wasm_get_visualization_labs());
    },
    checkKnightHop(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_check_knight_hop(ptr, len))
      );
    },
    gradeMemoryReconstruction(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_grade_memory_reconstruction(ptr, len))
      );
    },
    listBuiltinRepertoires() {
      return readResult(wasmExports.studio_wasm_list_builtin_repertoires());
    },
    buildRepertoireFromPgn(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_build_repertoire_from_pgn(ptr, len))
      );
    },
    addRepertoireMove(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_add_repertoire_move(ptr, len))
      );
    },
    evaluateRepertoireDrill(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_evaluate_repertoire_drill(ptr, len))
      );
    },
    listMasterGames(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_list_master_games(ptr, len))
      );
    },
    inspectTablebasePosition(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_inspect_tablebase_position(ptr, len))
      );
    },
    parseTablebaseResponse(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_parse_tablebase_response(ptr, len))
      );
    },
    sampleOpponentPrepPgn() {
      return readResult(wasmExports.studio_wasm_sample_opponent_prep_pgn());
    },
    analyzeOpponentPgn(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_analyze_opponent_pgn(ptr, len))
      );
    },
    verifyDeepCalculation(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_verify_deep_calculation(ptr, len))
      );
    },
    validateStudyNote(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_validate_study_note(ptr, len))
      );
    },
    scheduleFsrsReview(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_schedule_fsrs_review(ptr, len))
      );
    },
    analyzeMistakeDna(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_analyze_mistake_dna(ptr, len))
      );
    },
    rankAdaptiveQueue(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_rank_adaptive_queue(ptr, len))
      );
    },
    exportSyncBundle(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_export_sync_bundle(ptr, len))
      );
    },
    verifyAndMergeSyncBundle(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_verify_and_merge_sync_bundle(ptr, len))
      );
    },
    buildVideoRenderPlan(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_build_video_render_plan(ptr, len))
      );
    },
    selectSparringMove(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_select_sparring_move(ptr, len))
      );
    },
    getCertificationOverview(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_get_certification_overview(ptr, len))
      );
    },
    evaluateCertificationExam(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_evaluate_certification_exam(ptr, len))
      );
    },
    getTimedTacticalLadder() {
      return readResult(wasmExports.studio_wasm_get_timed_tactical_ladder());
    },
    completeTimedTacticalRun(payloadJson) {
      return withUtf8(payloadJson || '{}', (ptr, len) =>
        readResult(wasmExports.studio_wasm_complete_timed_tactical_run(ptr, len))
      );
    },
  };

  let syncChannel = null;
  const syncSubscribers = new Map();
  let nextSyncSubId = 1;

  function ensureSyncChannel() {
    if (syncChannel) return syncChannel;
    if (typeof BroadcastChannel === 'undefined') return null;
    syncChannel = new BroadcastChannel('chess_mastery_studio_sync');
    syncChannel.onmessage = (event) => {
      const msg = event && event.data;
      if (!msg || msg.type !== 'fen_sync' || typeof msg.fen !== 'string') return;
      const sender = typeof msg.senderId === 'string' ? msg.senderId : '';
      for (const cb of syncSubscribers.values()) {
        try {
          cb(msg.fen, sender);
        } catch (_) {}
      }
    };
    return syncChannel;
  }

  window.chessStudioWorkspaceWindow = {
    readConfig() {
      try {
        const params = new URLSearchParams(window.location.search || '');
        return JSON.stringify({
          view: params.get('view') || 'studio',
          fen: params.get('fen') || '',
        });
      } catch (_) {
        return '{"view":"studio","fen":""}';
      }
    },

    openCompanionWindow(role, fen) {
      try {
        const target = new URL(window.location.href);
        target.searchParams.set('view', role || 'inspector');
        if (fen && fen.trim().length > 0) {
          target.searchParams.set('fen', fen.trim());
        } else {
          target.searchParams.delete('fen');
        }
        const win = window.open(
          target.toString(),
          'chess_mastery_companion_' + (role || 'inspector'),
          'popup=yes,width=920,height=900,resizable=yes,scrollbars=yes'
        );
        return win !== null;
      } catch (_) {
        return false;
      }
    },

    broadcastFen(fen, senderId) {
      try {
        const ch = ensureSyncChannel();
        if (ch && fen) {
          ch.postMessage({ type: 'fen_sync', fen, senderId: senderId || '' });
        }
      } catch (_) {}
    },

    subscribeFen(callback) {
      ensureSyncChannel();
      const id = nextSyncSubId++;
      syncSubscribers.set(id, callback);
      return id;
    },

    unsubscribeFen(id) {
      syncSubscribers.delete(id);
    },
  };

  window.chessStudioWebEngine = {
    detectCapabilities() {
      try {
        const coi = globalThis.crossOriginIsolated === true;
        const sab = typeof SharedArrayBuffer === 'function';
        const wasm =
          typeof WebAssembly === 'object' &&
          typeof WebAssembly.instantiate === 'function';
        const cores = Number(globalThis.navigator?.hardwareConcurrency || 1);
        return JSON.stringify({
          crossOriginIsolated: coi,
          sharedArrayBuffer: sab,
          wasmSupported: wasm,
          hardwareConcurrency: Number.isFinite(cores) && cores > 0 ? cores : 1,
        });
      } catch (_) {
        return JSON.stringify({
          crossOriginIsolated: false,
          sharedArrayBuffer: false,
          wasmSupported: false,
          hardwareConcurrency: 1,
        });
      }
    },
  };
})();

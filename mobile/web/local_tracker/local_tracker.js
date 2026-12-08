// The page side of in-browser tracking: starts worker.js and gives the app
// WebSocket-like connections to it (lib/services/network/local_channel_web.dart).
(function () {
  var base = document.currentScript.src.replace(/[^/]*$/, '');
  var worker = null;
  var state = 'idle'; // idle, loading, ready, failed
  var loadMs = null;
  var failure = null;
  var connections = {};
  var nextId = 1;
  var waiting = [];

  function settle() {
    var callbacks = waiting;
    waiting = [];
    callbacks.forEach(function (callback) { callback(); });
  }

  function boot() {
    if (worker) return;
    state = 'loading';
    try {
      worker = new Worker(base + 'worker.js', { type: 'module' });
    } catch (error) {
      state = 'failed';
      failure = String(error);
      settle();
      return;
    }
    worker.onmessage = function (event) {
      var m = event.data;
      if (m.kind === 'ready') {
        state = 'ready';
        loadMs = m.ms;
        settle();
      } else if (m.kind === 'failed') {
        state = 'failed';
        failure = m.error;
        settle();
      } else if (m.kind === 'opened') {
        var opened = connections[m.cid];
        if (opened) opened.onOpen();
      } else if (m.kind === 'message') {
        var c = connections[m.cid];
        if (c) c.onMessage(m.data);
      }
    };
    worker.onerror = function (event) {
      state = 'failed';
      failure = (event && event.message) || 'the tracker could not start';
      settle();
      Object.keys(connections).forEach(function (cid) { connections[cid].onClose(failure); });
    };
  }

  window.handsOnLocalTracker = {
    supported: typeof WebAssembly === 'object' && typeof Worker === 'function',
    preload: boot,
    state: function () { return state; },
    loadMs: function () { return loadMs; },
    failure: function () { return failure; },
    // onOpen once the tracker is loaded, onMessage(text) per reply,
    // onClose(reason) if it failed. Returns {send(textOrArrayBuffer), close()}.
    connect: function (onOpen, onMessage, onClose) {
      boot();
      var cid = nextId++;
      connections[cid] = { onOpen: onOpen, onMessage: onMessage, onClose: onClose };
      function start() {
        if (state === 'failed') {
          delete connections[cid];
          onClose(failure);
        } else {
          worker.postMessage({ kind: 'open', cid: cid });
        }
      }
      if (state === 'ready' || state === 'failed') start(); else waiting.push(start);
      return {
        send: function (data) {
          if (!connections[cid]) return;
          if (typeof data === 'string') {
            worker.postMessage({ kind: 'text', cid: cid, data: data });
          } else {
            // A copy the worker owns: the app may reuse its bytes.
            var copy = data instanceof ArrayBuffer ? data.slice(0) : data.slice().buffer;
            worker.postMessage({ kind: 'bytes', cid: cid, data: copy }, [copy]);
          }
        },
        close: function () {
          if (!connections[cid]) return;
          delete connections[cid];
          if (worker) worker.postMessage({ kind: 'close', cid: cid });
        },
      };
    },
  };
})();

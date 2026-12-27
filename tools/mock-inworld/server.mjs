// A local stand-in for the Inworld endpoints the app uses, so the app and
// its tests can run without an API key:
//
//   WS   /stt/v1/transcribe:streamBidirectional       streaming STT
//   POST /v1/chat/completions                         chat completions (SSE)
//   GET  /llm/v1alpha/models                          the key check in Settings
//   POST /tts/v1/voice:stream                         streaming TTS (NDJSON)
//
// The STT socket does not recognize speech. It plays back a script, paced by
// how much audio it has received, so interims, revisions, finals, and turn
// gaps arrive with realistic timing. TTS does not speak either: it answers
// with a tone as long as the text would take to say. Message shapes and the
// authentication failure behavior follow the Inworld docs and the live endpoint.
//
// Run:  node server.mjs [--port 8788]

import { createServer } from 'node:http';
import { pathToFileURL } from 'node:url';

import { WebSocketServer } from 'ws';

import { handleCompletion } from './completions.mjs';
import { createFaults } from './faults.mjs';
import { json, readBody } from './http.mjs';
import { MODELS } from './models.mjs';
import { DEFAULT_SCRIPT } from './script.mjs';
import { handleSpeech } from './speech.mjs';
import { handleSTT } from './stt.mjs';

export { DEFAULT_SCRIPT };

const STT_PATH = '/stt/v1/transcribe:streamBidirectional';

export async function startMockInworld({
  port = 0,
  host = '127.0.0.1',
  apiKey = 'mock-api-key',
  script = DEFAULT_SCRIPT,
  wordMs = 280,
  finalDelayMs = 500,
  gapMs = 900,
  chunkDelayMs = 30,
  speechMsPerCharacter = 60,
  verbose = false,
} = {}) {
  const faults = createFaults();
  const stats = { sttConnections: 0, sttAuthFailures: 0, completions: 0, audioMs: 0, speechRequests: 0, speechCharacters: 0 };
  const received = { lastCompletion: null, lastSTTConfig: null, lastSpeech: null }; // request bodies, for assertions
  const log = (...args) => verbose && console.log('[mock-inworld]', ...args);
  const hasApiKey = ({ headers }) => [`Basic ${apiKey}`, `Bearer ${apiKey}`].includes(headers.authorization);
  const timing = { wordMs, finalDelayMs, gapMs, chunkDelayMs, speechMsPerCharacter };
  const mock = { script, faults, stats, received, timing, hasApiKey, log };

  // What the app calls. Each needs the API key, and fails with 401 without it.
  const api = {
    'POST /v1/chat/completions': (req, res) => handleCompletion(mock, req, res),
    'POST /tts/v1/voice:stream': (req, res) => handleSpeech(mock, req, res),
    'GET /llm/v1alpha/models': (req, res) => json(res, 200, { models: MODELS }),
  };
  // Controls for tests and scripts.
  const controls = {
    'POST /__mock/faults': async (req, res) => json(res, 200, Object.assign(faults, await readBody(req))),
    'POST /__mock/drop': (req, res) => {
      dropConnections();
      json(res, 200, { dropped: true });
    },
    'GET /__mock/stats': (req, res) => json(res, 200, { ...stats, ...received }),
  };

  const server = createServer(async (req, res) => {
    try {
      const route = `${req.method} ${new URL(req.url, 'http://localhost').pathname}`;
      if (Object.hasOwn(controls, route)) return await controls[route](req, res);
      if (!Object.hasOwn(api, route)) return json(res, 404, { error: { message: 'not found' } });
      if (!hasApiKey(req)) return json(res, 401, { error: { message: 'Unauthorized' } });
      await api[route](req, res);
    } catch (error) {
      log('request failed', error);
      if (!res.headersSent) json(res, 500, { error: { message: 'mock failure' } });
      else res.destroy();
    }
  });

  const wss = new WebSocketServer({ noServer: true });
  server.on('upgrade', (req, socket, head) => {
    const { pathname } = new URL(req.url, 'http://localhost');
    if (pathname !== STT_PATH) return socket.destroy();
    wss.handleUpgrade(req, socket, head, (ws) => handleSTT(mock, ws, req));
  });

  // Cuts every open STT connection without a close frame, like a network drop.
  function dropConnections() {
    wss.clients.forEach((ws) => ws.terminate());
  }

  await new Promise((resolve) => server.listen(port, host, resolve));
  const address = server.address();

  return {
    url: `http://${host}:${address.port}`,
    apiKey,
    faults,
    stats,
    received,
    script,
    dropConnections,
    close: async () => {
      dropConnections();
      server.closeAllConnections();
      await new Promise((resolve) => server.close(resolve));
    },
  };
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const portFlag = process.argv.indexOf('--port');
  const port = portFlag === -1 ? 8788 : Number(process.argv[portFlag + 1]);
  const mock = await startMockInworld({ port, verbose: process.argv.includes('--verbose') });
  console.log(`Mock Inworld listening on ${mock.url} (API key: ${mock.apiKey})`);
}

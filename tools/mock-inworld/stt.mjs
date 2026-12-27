import { ScriptPlayback } from './script-playback.mjs';

// One streaming STT connection.
export function handleSTT({ hasApiKey, script, faults, stats, received, timing, log }, ws, req) {
  const send = (payload) => ws.readyState === ws.OPEN && ws.send(JSON.stringify(payload));

  // Like the real endpoint, the upgrade succeeds and an authentication
  // failure arrives as an error frame followed by a normal close: code 16
  // without credentials, code 7 with wrong ones.
  if (!hasApiKey(req)) {
    stats.sttAuthFailures += 1;
    send(
      req.headers.authorization
        ? { error: { code: 7, message: 'Invalid authorization credentials', details: [] } }
        : {
            error: {
              code: 16,
              message: 'authentication is required',
              details: [{ errorType: 'SESSION_TOKEN_INVALID', reconnectType: 'NO_RETRY', maxRetries: 0 }],
            },
          },
    );
    setTimeout(() => ws.close(1000), 20);
    return;
  }

  stats.sttConnections += 1;
  const dropAfterMs = faults.dropAfterAudioMs;
  faults.dropAfterAudioMs = null;

  let config = null;
  let audioMs = 0;
  let bytesPerMs = 32;
  let closing = false;
  const playback = new ScriptPlayback(script, timing, (result) => send({ result }));

  function onAudio(byteLength) {
    if (!config || closing) return;
    audioMs += byteLength / bytesPerMs;
    stats.audioMs += byteLength / bytesPerMs;
    if (dropAfterMs !== null && audioMs >= dropAfterMs) {
      log('dropping connection after', Math.round(audioMs), 'ms of audio');
      return ws.terminate();
    }
    playback.advance(audioMs);
  }

  ws.on('message', (data, isBinary) => {
    if (isBinary) {
      if (config?.binary) return onAudio(data.length);
      return send({ error: { code: 3, message: 'binary audio requires audioProtocol BINARY' } });
    }
    let message;
    try {
      message = JSON.parse(data.toString('utf8'));
    } catch {
      return ws.close(1003);
    }

    if (!config) {
      // A malformed first message closes the socket without an error frame.
      const tc = message.transcribeConfig;
      if (!tc) return ws.close();
      if (tc.audioEncoding !== 'LINEAR16') {
        return send({ error: { code: 3, message: 'invalid transcribe config: unsupported audio encoding' } });
      }
      config = { ...tc, binary: message.audioProtocol === 'BINARY' };
      received.lastSTTConfig = message;
      bytesPerMs = ((tc.sampleRateHertz ?? 16000) * 2 * (tc.numberOfChannels ?? 1)) / 1000;
      return log('stt configured', JSON.stringify(config));
    }
    if (message.audioChunk) return onAudio(Buffer.from(message.audioChunk.content ?? '', 'base64').length);
    if (message.endTurn) return playback.finalizePartial(audioMs);
    if (message.closeStream) {
      closing = true;
      playback.finalizePartial(audioMs);
      send({ result: { usage: { transcribedAudioMs: Math.round(audioMs), modelId: config.modelId } } });
      return ws.close(1000);
    }
  });
}

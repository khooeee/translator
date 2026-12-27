import { takeFault } from './faults.mjs';
import { json, readBody, sleep } from './http.mjs';

// A quiet 220 Hz tone, about as long as the text takes to say, in chunks
// of 100 ms. PCM is headerless signed 16-bit little-endian mono.
export async function handleSpeech({ faults, stats, received, timing }, req, res) {
  const body = await readBody(req);
  stats.speechRequests += 1;
  received.lastSpeech = body;
  const text = body.text ?? '';
  if (!text || !body.voiceId || !body.modelId) {
    return json(res, 400, { code: 3, message: 'text, voiceId and modelId are required', details: [] });
  }
  const speakingRate = body.audioConfig?.speakingRate ?? 1;
  if (typeof speakingRate !== 'number' || speakingRate < 0.5 || speakingRate > 1.5) {
    return json(res, 400, { code: 3, message: 'speakingRate must be between 0.5 and 1.5', details: [] });
  }
  if (takeFault(faults, 'failSpeech')) {
    return json(res, faults.speechStatus, { code: 13, message: 'injected failure', details: [] });
  }
  stats.speechCharacters += text.length;

  const rate = body.audioConfig?.sampleRateHertz ?? 24000;
  const spokenMs = Math.max(300, (text.length * timing.speechMsPerCharacter) / speakingRate);
  const samples = Math.round((spokenMs / 1000) * rate);
  const chunkSamples = rate / 10;
  const chunks = Math.ceil(samples / chunkSamples);
  const breakAt = takeFault(faults, 'breakSpeech') ? Math.ceil(chunks / 2) : -1;

  res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
  if (faults.stallSpeechMs > 0) await sleep(faults.stallSpeechMs);
  for (let index = 0; index < chunks; index += 1) {
    if (res.destroyed) return;
    await sleep(timing.chunkDelayMs);
    if (res.destroyed) return;
    if (index === breakAt) {
      return res.end(`${JSON.stringify({ error: { code: 13, message: 'injected failure', details: [] } })}\n`);
    }
    const start = index * chunkSamples;
    const pcm = Buffer.alloc(Math.min(chunkSamples, samples - start) * 2);
    for (let i = 0; i < pcm.length / 2; i += 1) {
      pcm.writeInt16LE(Math.round(Math.sin((2 * Math.PI * 220 * (start + i)) / rate) * 3000), i * 2);
    }
    const usage = { processedCharactersCount: index === chunks - 1 ? text.length : 0, modelId: body.modelId };
    res.write(`${JSON.stringify({ result: { audioContent: pcm.toString('base64'), usage } })}\n`);
  }
  res.end();
}

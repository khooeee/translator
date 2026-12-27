import { takeFault } from './faults.mjs';
import { json, readBody, sleep } from './http.mjs';
import { mockTranslation, parseTranslationRequest } from './translation.mjs';

// Chat completions, streamed as server-sent events or answered whole.
export async function handleCompletion({ script, faults, stats, received, timing }, req, res) {
  const body = await readBody(req);
  stats.completions += 1;
  received.lastCompletion = body;
  if (takeFault(faults, 'failCompletions')) {
    return json(res, faults.completionStatus, { error: { message: 'injected failure' } });
  }

  const reply = mockTranslation(script, parseTranslationRequest(body));
  const usage = {
    prompt_tokens: Math.ceil(JSON.stringify(body.messages ?? []).length / 4),
    completion_tokens: Math.ceil(reply.length / 4),
  };
  const model = body.model ?? 'mock/model';

  if (!body.stream) {
    return json(res, 200, {
      model,
      choices: [{ message: { role: 'assistant', content: reply }, finish_reason: 'stop' }],
      usage,
    });
  }

  const chunk = (delta, finishReason = null, extra = {}) =>
    res.write(
      `data: ${JSON.stringify({
        id: 'chatcmpl-mock',
        object: 'chat.completion.chunk',
        model,
        choices: [{ index: 0, delta, finish_reason: finishReason }],
        ...extra,
      })}\n\n`,
    );

  if (faults.stallCompletionMs > 0) await sleep(faults.stallCompletionMs);
  if (res.destroyed) return;
  res.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-store' });
  chunk({ role: 'assistant', content: null });

  // Split on word boundaries, keeping the language line in the first piece.
  const pieces = reply.match(/^\S+\n\S*|\s*\S+/g) ?? [reply];
  const breakAt = takeFault(faults, 'breakCompletions') ? Math.ceil(pieces.length / 2) : -1;
  for (const [index, piece] of pieces.entries()) {
    if (index === breakAt) return res.end();
    await sleep(timing.chunkDelayMs);
    if (res.destroyed) return;
    chunk({ content: piece });
  }
  chunk({}, 'stop');
  chunk({}, null, { usage });
  res.end('data: [DONE]\n\n');
}

// Failure injection, settable from tests or POST /__mock/faults.
export const createFaults = () => ({
  dropAfterAudioMs: null, // cut the next STT connection, without a close frame, after this much audio
  failCompletions: 0, // fail the next N completions with completionStatus
  completionStatus: 500,
  stallCompletionMs: 0, // delay before the first completion chunk
  breakCompletions: 0, // end the next N completion streams without [DONE]
  failSpeech: 0, // fail the next N TTS requests with speechStatus
  speechStatus: 500,
  stallSpeechMs: 0, // delay before the first TTS chunk, to stand in for time-to-first-audio
  breakSpeech: 0, // fail the next N TTS streams halfway, with an in-band error
});

// Uses up one of the injected failures counted by `name`, if any are left.
export function takeFault(faults, name) {
  if (!(faults[name] > 0)) return false;
  faults[name] -= 1;
  return true;
}

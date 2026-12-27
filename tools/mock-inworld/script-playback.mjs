// Interims look like raw recognition: no punctuation or capitals. The final
// then revises the whole phrase, as the real service does.
const rough = (words) => words.join(' ').toLowerCase().replace(/[.,!?¿¡。、؟]/g, '').trim();

// Turns the script into recognition results, paced by audio time.
export class ScriptPlayback {
  #script;
  #timing;
  #send;
  #line = 0;
  #lineStartMs = 200; // audio time at which the current line begins
  #wordsEmitted = 0; // words of the current line sent as interims
  #turnStartWord = 0; // first word of the current turn within the line
  #speaking = false;

  constructor(script, { wordMs, finalDelayMs, gapMs }, send) {
    this.#script = script;
    this.#timing = { wordMs, finalDelayMs, gapMs };
    this.#send = send;
  }

  // Emits everything the script schedules up to the current audio time.
  advance(audioMs) {
    const { wordMs, finalDelayMs } = this.#timing;
    for (;;) {
      const words = this.#words;
      if (!this.#speaking) {
        if (audioMs < this.#lineStartMs) return;
        this.#speaking = true;
        this.#send({ speechStarted: { startTimeMs: Math.round(this.#lineStartMs), confidence: 0.9 } });
      }
      if (this.#wordsEmitted < words.length) {
        const dueMs = this.#lineStartMs + (this.#wordsEmitted + 1) * wordMs;
        if (audioMs < dueMs) return;
        this.#wordsEmitted += 1;
        this.#send({ transcription: { transcript: rough(words.slice(this.#turnStartWord, this.#wordsEmitted)), isFinal: false } });
        continue;
      }
      const finalMs = this.#lineStartMs + words.length * wordMs + finalDelayMs;
      if (audioMs < finalMs) return;
      this.#send({ speechStopped: { silenceDurationMs: finalDelayMs } });
      // A turn that began mid-line (after endTurn) finalizes only its own words.
      this.#finalize(this.#turnStartWord === 0 ? this.#text : words.slice(this.#turnStartWord).join(' '));
      this.#nextLine(finalMs);
    }
  }

  // Finalizes whatever the current turn has produced so far.
  finalizePartial(audioMs) {
    if (!this.#speaking || this.#wordsEmitted === this.#turnStartWord) return;
    const words = this.#words;
    this.#finalize(words.slice(this.#turnStartWord, this.#wordsEmitted).join(' '));
    if (this.#wordsEmitted >= words.length) this.#nextLine(audioMs);
    else this.#turnStartWord = this.#wordsEmitted;
  }

  get #text() {
    return this.#script[this.#line % this.#script.length].text;
  }

  get #words() {
    return this.#text.split(/\s+/);
  }

  #finalize(transcript) {
    const silenceDurationMs = this.#timing.finalDelayMs;
    this.#send({ transcription: { transcript, isFinal: true, wordTimestamps: [], voiceProfile: null, silenceDurationMs } });
  }

  #nextLine(atMs) {
    this.#line += 1;
    this.#lineStartMs = atMs + this.#timing.gapMs;
    this.#wordsEmitted = 0;
    this.#turnStartWord = 0;
    this.#speaking = false;
  }
}

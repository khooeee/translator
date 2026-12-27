const isLanguageCode = (value) => typeof value === 'string' && /^[a-z]{2,3}$/.test(value);

// Reads the translator's JSON envelope out of a chat completion request.
export function parseTranslationRequest(body) {
  const last = body.messages?.at(-1)?.content ?? '';
  let request;
  try {
    request = JSON.parse(last);
  } catch {
    // Not the translator's envelope; echo the raw message.
  }
  const targetLanguage = isLanguageCode(request?.targetLanguage) ? request.targetLanguage : 'en';
  const isTwoWay = request?.bidirectional === true && isLanguageCode(request.sourceLanguage) &&
    request.sourceLanguage !== targetLanguage;
  return {
    phrase: request?.phrase ?? last,
    targetLanguage,
    reverseLanguage: isTwoWay ? request.sourceLanguage : undefined,
  };
}

// The reply the translation prompt asks for: a language code, then the text.
export function mockTranslation(script, { phrase, targetLanguage, reverseLanguage }) {
  const line = script.findLast((candidate) => candidate.text === phrase);
  const source = line ?? script.find((candidate) => candidate.text.includes(phrase));
  const language = source?.language ?? 'en';
  if (reverseLanguage) {
    if (language === targetLanguage) targetLanguage = reverseLanguage;
    else if (language !== reverseLanguage) return `${language}\n`;
  }
  if (targetLanguage !== 'en') {
    const text = language === targetLanguage ? phrase : `[mock ${targetLanguage}]`;
    return `${language}\n${text}`;
  }
  if (line) return `${line.language}\n${line.english}`;
  // A turn cut short (endTurn, closeStream) is a piece of a script line:
  // keep that line's language, and mark the English as not a real translation.
  if (source) return language === 'en' ? `en\n${phrase}` : `${language}\n[mock] ${phrase}`;
  return `en\n${phrase}`;
}

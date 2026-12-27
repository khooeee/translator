// The catalog behind the app's key check and model list.
export const MODELS = [
  { id: 'google-ai-studio/gemini-3.5-flash-lite', model: 'gemini-3.5-flash-lite', provider: 'google-ai-studio', isSupported: true, endpoints: ['/v1/chat/completions'], pricing: { promptToken: 3e-7, completionToken: 2.5e-6 } },
  { id: 'anthropic/claude-haiku-5-5', model: 'claude-haiku-5-5', provider: 'anthropic', isSupported: true, endpoints: ['/v1/chat/completions'], pricing: { promptToken: 1e-6, completionToken: 5e-6 } },
  { id: 'google-ai-studio/gemini-3.8-flash', model: 'gemini-3.8-flash', provider: 'google-ai-studio', isSupported: true, endpoints: ['/v1/chat/completions'], pricing: { promptToken: 7.5e-7, completionToken: 3.75e-6 } },
  { id: 'openai/gpt-5.2', model: 'gpt-5.2', provider: 'openai', isSupported: true, endpoints: ['/v1/chat/completions'] },
];

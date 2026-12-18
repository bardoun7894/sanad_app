'use strict';

/**
 * Server-side Admin Dashboard AI Chat callable (`adminAiChat`).
 *
 * Replaces direct browser-side Gemini calls in `AiAssistantPanel` so:
 * 1. The Gemini API key NEVER leaves the server or fails on pre-login Web load.
 * 2. Both `admin` and `owner` accounts (custom claims OR Firestore role) work.
 * 3. Uses verified non-empty Gemini models (`gemini-4-hydrogen` primary with
 *    `gemini-3.8-flash` and `gemini-2.5-flash` fallbacks).
 */

const DEFAULT_ADMIN_AI_MODELS = Object.freeze([
  'gemini-4-hydrogen',
  'gemini-3.8-flash',
  'gemini-2.5-flash',
]);

const MAX_HISTORY_TURNS = 30;
const MAX_MESSAGE_CHARS = 8000;

function normalizeAdminChatMessages(rawMessages) {
  if (!Array.isArray(rawMessages) || rawMessages.length === 0) {
    return null;
  }

  const normalized = [];
  for (const raw of rawMessages.slice(-MAX_HISTORY_TURNS)) {
    if (!raw || typeof raw !== 'object') continue;
    const roleRaw = String(raw.role || 'user').trim().toLowerCase();
    const role =
      roleRaw === 'model' || roleRaw === 'assistant' || roleRaw === 'bot'
        ? 'model'
        : 'user';
    const text = String(raw.content || '')
      .trim()
      .slice(0, MAX_MESSAGE_CHARS);
    if (!text) continue;
    normalized.push({ role, parts: [{ text }] });
  }

  if (normalized.length === 0) return null;

  const history = normalized.slice(0, -1);
  // Gemini rejects a chat history that begins with a model turn.
  while (history.length > 0 && history[0].role !== 'user') {
    history.shift();
  }

  const lastMessage = normalized[normalized.length - 1].parts[0].text;
  return { history, lastMessage };
}

function createAdminAiChatHandler({
  db,
  functions,
  GoogleGenerativeAI,
  resolveGeminiKey,
  isAdminCaller,
}) {
  return functions
    .runWith({ timeoutSeconds: 60, memory: '256MB' })
    .https.onCall(async (data, context) => {
      if (!context || !context.auth || !context.auth.uid) {
        throw new functions.https.HttpsError(
          'unauthenticated',
          'Authentication required'
        );
      }

      const allowed = await isAdminCaller(db, context);
      if (!allowed) {
        throw new functions.https.HttpsError(
          'permission-denied',
          'Admin access required'
        );
      }

      const parsed = normalizeAdminChatMessages(data && data.messages);
      if (!parsed) {
        throw new functions.https.HttpsError(
          'invalid-argument',
          'messages array with at least one non-empty message is required'
        );
      }

      const systemPrompt = String((data && data.systemPrompt) || '').trim();
      const requestedMaxTokens = Number(data && data.maxOutputTokens);
      const maxOutputTokens =
        Number.isFinite(requestedMaxTokens) &&
        requestedMaxTokens >= 256 &&
        requestedMaxTokens <= 4096
          ? Math.floor(requestedMaxTokens)
          : 2048;

      const apiKey = await resolveGeminiKey();
      if (!apiKey || !GoogleGenerativeAI) {
        throw new functions.https.HttpsError(
          'failed-precondition',
          'Gemini API key is not configured on the server'
        );
      }

      const genAI = new GoogleGenerativeAI(apiKey);
      let lastError = null;

      for (const modelName of DEFAULT_ADMIN_AI_MODELS) {
        try {
          const modelConfig = { model: modelName };
          if (systemPrompt) {
            modelConfig.systemInstruction = systemPrompt;
          }
          const model = genAI.getGenerativeModel(modelConfig);
          const chat = model.startChat({
            history: parsed.history,
            generationConfig: {
              maxOutputTokens,
              temperature: 0.5,
            },
          });
          const result = await chat.sendMessage(parsed.lastMessage);
          const response = await result.response;
          const text = String(response.text() || '').trim();
          if (!text) {
            lastError = new Error(`${modelName} returned empty text`);
            continue;
          }
          const tokensUsed =
            (response.usageMetadata &&
              response.usageMetadata.totalTokenCount) ||
            0;
          return {
            content: text,
            model: modelName,
            tokensUsed,
          };
        } catch (err) {
          lastError = err;
          console.warn(
            `[adminAiChat] ${modelName} failed: ${err && (err.status || err.message)}`
          );
        }
      }

      const msg = String((lastError && lastError.message) || 'AI request failed');
      const isQuota =
        msg.toLowerCase().includes('quota') ||
        msg.toLowerCase().includes('resource_exhausted') ||
        msg.includes('429');
      throw new functions.https.HttpsError(
        isQuota ? 'resource-exhausted' : 'internal',
        isQuota ? 'AI quota exceeded' : 'Admin AI chat failed'
      );
    });
}

module.exports = {
  DEFAULT_ADMIN_AI_MODELS,
  normalizeAdminChatMessages,
  createAdminAiChatHandler,
};

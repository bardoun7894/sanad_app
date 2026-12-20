'use strict';

/**
 * Server-side Admin Dashboard AI Chat callable (`adminAiChat`).
 *
 * Replaces direct browser-side Gemini calls in `AiAssistantPanel` so:
 * 1. The Gemini API key NEVER leaves the server or fails on pre-login Web load.
 * 2. Both `admin` and `owner` accounts (custom claims OR Firestore role) work.
 * 3. Uses centralized `aiConfig` Gemini models (`gemini-4-helium` default with
 *    automatic fallback cascade).
 */

const {
  DEFAULT_AI_CONFIG,
  resolveAiConfig,
  classifyAiError,
} = require('./aiConfig');

const DEFAULT_ADMIN_AI_MODELS = DEFAULT_AI_CONFIG.adminModels;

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
          'Gemini API key is not configured on the server',
          { errorCode: 'missing_api_key' }
        );
      }

      const aiConfig = await resolveAiConfig(db);
      const modelsToTry = aiConfig.adminModels;
      const genAI = new GoogleGenerativeAI(apiKey);
      let lastError = null;

      for (let idx = 0; idx < modelsToTry.length; idx++) {
        const modelName = modelsToTry[idx];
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
            fallbackUsed: idx > 0,
            tokensUsed,
          };
        } catch (err) {
          lastError = err;
          console.warn(
            `[adminAiChat] ${modelName} failed: ${err && (err.status || err.message)}`
          );
        }
      }

      const classified = classifyAiError(lastError);
      const grpcCode =
        classified.errorCode === 'quota_exceeded'
          ? 'resource-exhausted'
          : classified.errorCode === 'timeout'
            ? 'deadline-exceeded'
            : classified.errorCode === 'invalid_key'
              ? 'failed-precondition'
              : 'internal';
      throw new functions.https.HttpsError(
        grpcCode,
        classified.arabicMessage,
        { errorCode: classified.errorCode }
      );
    });
}

module.exports = {
  DEFAULT_ADMIN_AI_MODELS,
  normalizeAdminChatMessages,
  createAdminAiChatHandler,
};

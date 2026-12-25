import { selectedModel, settings } from "@slotswap/domain/search/settings";
import { enabled, setting } from "@slotswap/domain/search/provider";
// Both transcription paths use the same optional vocabulary without forcing a locale.
export function regionalVoiceHints(model: string) {
  return model === "gpt-transcribe" || model === "gpt-live-transcribe"
    ? {
        keywords: [
          "Kudla",
          "ಕುಡ್ಲ",
          "Mangaluru",
          "Kadri",
          "Bejai",
          "ಎಂಕ್",
          "ಬೋಡು",
          "ಇನಿ",
          "ಎಲ್ಲೆ",
          "ಕಾಂಡೆ",
          "ಬ್ಯಾಡ್ಮಿಂಟನ್ ಕೋರ್ಟ್",
          "ಫುಟ್ಬಾಲ್ ಟರ್ಫ್",
          "ರೆಸ್ಟೋರೆಂಟ್",
          "ಗೇಮಿಂಗ್ ಸೆಂಟರ್",
          "ಕೋವರ್ಕಿಂಗ್",
          "ಫಿಟ್ನೆಸ್",
          "ಸ್ಟುಡಿಯೋ",
          "ಹೋಟೆಲ್",
        ],
      }
    : {};
}
export async function voiceConfig() {
  const cfg = await settings();
  return {
    available: enabled("AI_VOICE_SEARCH_ENABLED") && cfg.features.voice,
    live:
      process.env.AI_LIVE_VOICE_SEARCH_ENABLED === "true" &&
      enabled("AI_VOICE_SEARCH_ENABLED") &&
      cfg.features.voice,
    maxSeconds: Math.min(
      setting("AI_VOICE_MAX_DURATION_SECONDS", 15, 1, 60),
      cfg.voiceLimits.seconds ?? 60,
    ),
    maxBytes:
      Math.min(
        setting("AI_VOICE_MAX_FILE_SIZE_MB", 5, 1, 20),
        cfg.voiceLimits.megabytes ?? 20,
      ) * 1048576,
    model: selectedModel("voice", cfg.models),
  };
}

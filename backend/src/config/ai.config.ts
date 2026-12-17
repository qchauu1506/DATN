
import "dotenv/config";

export interface GeminiConfig {
  apiKey: string;
  model: string;
  timeoutMs: number;
}

export const getGeminiConfig =
  (): GeminiConfig => {
    return {
      apiKey: (
        process.env.GEMINI_API_KEY ?? ""
      ).trim(),

      model: (
        process.env.GEMINI_MODEL ?? ""
      ).trim(),

      timeoutMs: 90000,
    };
  };

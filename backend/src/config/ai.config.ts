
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


export const getTrainedModelConfig = () => ({
  enabled: process.env.AI_SERVICE_ENABLED === "true",

  modelRepo: (
    process.env.AI_MODEL_REPO ??
    "Dieu02/qwen25-7b-lora-recruitment-ai-v4"
  ).trim(),

  baseUrl: (process.env.AI_SERVICE_URL ?? "")
    .trim()
    .replace(/\/+$/, ""),

  apiKey: (process.env.AI_SERVICE_KEY ?? "").trim(),

  timeoutMs: 60000,
});
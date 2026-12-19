import { z } from "zod";

import { getTrainedModelConfig } from "../../config/ai.config";

import { matchingResultSchema } from "../../validators/ai_result.validator";

// Cấu trúc kết quả từ Qwen 2.5 LoRA v4
const trainedModelSchema = z.object({
  success: z.literal(true),
  model_version: z.literal("v4"),

  data: z.object({
    match_score: z.number().finite().min(0).max(100),

    direct_matches: z.array(z.string()),

    transferable_skills: z.array(z.string()),

    missing_skills: z.array(z.string()),

    experience_gap: z.string(),

    suggestions: z.array(z.string()),
  }),
});

export const predictMatching = async (
  jdText: string,
  cvText: string
) => {
  const config = getTrainedModelConfig();

  // Mô hình chưa được triển khai
  if (
    !config.enabled ||
    !config.baseUrl ||
    !config.apiKey
  ) {
    return null;
  }

  try {
    const url = new URL(config.baseUrl);

    if (
      url.protocol !== "https:" ||
      url.username ||
      url.password ||
      url.search ||
      url.hash ||
      url.pathname !== "/"
    ) {
      return null;
    }

    // Thực hiện inference
    const response = await fetch(
      `${config.baseUrl}/api/v1/matching`,
      {
        method: "POST",

        redirect: "error",

        headers: {
          "Content-Type": "application/json",
          "X-API-Key": config.apiKey,
          "ngrok-skip-browser-warning": "true",
        },

        body: JSON.stringify({
          jd_text: jdText,
          cv_text: cvText,
        }),

        signal: AbortSignal.timeout(config.timeoutMs),
      }
    );

    if (!response.ok) {
      return null;
    }

    const raw = await response.json();

    const parsed = trainedModelSchema.safeParse(raw);

    if (!parsed.success) {
      return null;
    }

    const prediction = parsed.data.data;

    // Chuẩn hóa kết quả mô hình cho hệ thống Salio
    const result = matchingResultSchema.safeParse({
      score: prediction.match_score,

      matchedCriteria:
        prediction.direct_matches.slice(0, 20),

      experienceAnalysis:
        prediction.experience_gap,

      strengths: [
        ...new Set([
          ...prediction.direct_matches,
          ...prediction.transferable_skills,
        ]),
      ].slice(0, 20),

      missingSkills:
        prediction.missing_skills.slice(0, 20),

      recommendations:
        prediction.suggestions.slice(0, 20),
    });

    if (!result.success) {
      return null;
    }

    console.log("[AI Matching] Qwen LoRA inference completed");

    return {
      data: result.data,
      model: `qwen-lora:${config.modelRepo}`,
    };
  } catch {
    console.warn(
      "[AI Matching] Trained model unavailable. Using fallback."
    );

    return null;
  }
};
import { z } from "zod";

import { getTrainedModelConfig } from "../../config/ai.config";

import { matchingResultSchema } from "../../validators/ai_result.validator";

// Cấu trúc kết quả từ Recruitment AI
const trainedModelSchema = z.object({
  success: z.literal(true),

  model_version: z.literal("Recruitment AI"),

  adapter_sha256: z.string().regex(/^[a-f0-9]{64}$/),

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

  // Kiểm tra cấu hình dịch vụ Recruitment AI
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

    // Gửi JD và CV đến Recruitment AI Service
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
      console.warn(
        "[Recruitment AI] HTTP error:",
        response.status
      );

      return null;
    }

    const raw = await response.json();

    // Xác thực cấu trúc kết quả từ mô hình
    const parsed = trainedModelSchema.safeParse(raw);

    if (!parsed.success) {
      console.warn(
        "[Recruitment AI] Invalid model response"
      );

      return null;
    }

    const prediction = parsed.data.data;

    // Chuẩn hóa kết quả cho cấu trúc dữ liệu hiện tại
    const result = matchingResultSchema.safeParse({
      score: prediction.match_score,

      matchedCriteria:
        prediction.direct_matches.slice(0, 20),

      experienceAnalysis:
        prediction.experience_gap.trim() ||
        "Mô hình không nêu chênh lệch kinh nghiệm.",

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
      console.warn(
        "[Recruitment AI] Result validation failed"
      );

      return null;
    }

    console.log(
      "[AI Matching] Recruitment AI inference completed"
    );

    return {
      data: result.data,

      model: `recruitment-ai:${parsed.data.adapter_sha256}`,
    };

  } catch {
    console.warn(
      "[AI Matching] Recruitment AI unavailable"
    );

    return null;
  }
};
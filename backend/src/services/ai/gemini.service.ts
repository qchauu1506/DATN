
import { GoogleGenAI } from "@google/genai";

import { z } from "zod";

import {
  getGeminiConfig,
} from "../../config/ai.config";

import { AIError } from "./ai_error";

// ======================================
// 1. TYPES
// ======================================

export interface GeminiRequestOptions {
  temperature?: number;
  seed?: number;
  maxOutputTokens?: number;
}

export interface GeminiResult<T> {
  data: T;
  model: string;
}

// ======================================
// 2. CLIENT
// ======================================

let geminiClient:
  GoogleGenAI | undefined;

let currentApiKey = "";

const getGeminiClient = (
  apiKey: string
): GoogleGenAI => {
  if (
    !geminiClient ||
    currentApiKey !== apiKey
  ) {
    geminiClient =
      new GoogleGenAI({
        apiKey,
      });

    currentApiKey = apiKey;
  }

  return geminiClient;
};

// ======================================
// 3. ERROR HANDLER
// ======================================

const handleGeminiError = (
  error: unknown
): never => {
  if (error instanceof AIError) {
    throw error;
  }

  const details =
    typeof error === "object" &&
    error !== null
      ? error as {
          status?: number;
          statusCode?: number;
          name?: string;
        }
      : {};

  const status =
    details.status ??
    details.statusCode;

  if (status === 429) {
    throw new AIError(
      429,
      "Hệ thống AI đang đạt giới hạn " +
        "sử dụng. Vui lòng thử lại sau."
    );
  }

  if (
    status === 401 ||
    status === 403
  ) {
    throw new AIError(
      503,
      "Dịch vụ AI chưa được cấu hình đúng"
    );
  }

  if (status === 404) {
    throw new AIError(
      503,
      "Mô hình Gemini hiện tại không khả dụng"
    );
  }

  if (
    status === 408 ||
    status === 504 ||
    details.name === "AbortError" ||
    details.name === "TimeoutError"
  ) {
    throw new AIError(
      504,
      "AI phản hồi quá thời gian cho phép"
    );
  }

  if (status === 503) {
    throw new AIError(
      503,
      "Dịch vụ AI đang tạm thời quá tải"
    );
  }

  throw new AIError(
    502,
    "Không thể nhận kết quả từ Gemini"
  );
};

// ======================================
// 4. GENERATE JSON
// ======================================

export async function generateGeminiJSON<T>(
  prompt: string,
  payload: unknown,
  schema: z.ZodType<T>,
  options: GeminiRequestOptions = {}
): Promise<GeminiResult<T>> {
  const config = getGeminiConfig();

  if (
    !config.apiKey ||
    !config.model
  ) {
    throw new AIError(
      503,
      "Dịch vụ Gemini chưa được cấu hình"
    );
  }

  // Mặc định chỉ dùng dữ liệu demo.
  // Không cho phép gửi hồ sơ thật khi
  // chưa hoàn thiện chính sách dữ liệu.
  if (
    process.env.AI_DEMO_DATA_ONLY
      !== "true"
  ) {
    throw new AIError(
      503,
      "Dịch vụ AI hiện chỉ hỗ trợ " +
        "môi trường thử nghiệm"
    );
  }

  const client = getGeminiClient(
    config.apiKey
  );

  // Gemini chỉ hỗ trợ một tập con của JSON Schema.
  // Giới hạn độ dài chuỗi và refine vẫn được Zod kiểm tra.
  const responseJsonSchema = z.toJSONSchema(schema, {
    target: "draft-7",
    override: ({ jsonSchema }) => {
      delete jsonSchema.$schema;
      delete jsonSchema.minLength;
      delete jsonSchema.maxLength;
    },
  });
  delete responseJsonSchema.$schema;

  try {
    const response =
      await client.models.generateContent({
        model: config.model,

        contents: [
          {
            role: "user",

            parts: [
              {
                text: JSON.stringify(
                  payload
                ),
              },
            ],
          },
        ],

        config: {
          systemInstruction: prompt,

          temperature:
            options.temperature ?? 0,

          ...(options.seed !== undefined
            ? {
                seed: options.seed,
              }
            : {}),

          responseMimeType:
            "application/json",

          responseJsonSchema,

          maxOutputTokens:
            options.maxOutputTokens ??
            8192,

          httpOptions: {
            timeout: config.timeoutMs,
          },
        },
      });

    const finishReason =
      response.candidates?.[0]
        ?.finishReason;

    if (
      finishReason === "MAX_TOKENS"
    ) {
      throw new AIError(
        502,
        "Kết quả AI vượt quá giới hạn " +
          "độ dài phản hồi"
      );
    }

    if (
      finishReason &&
      finishReason !== "STOP"
    ) {
      throw new AIError(
        502,
        "Gemini chưa hoàn thành phản hồi"
      );
    }

    const text =
      response.text?.trim();

    if (!text) {
      throw new AIError(
        502,
        "Gemini không trả về nội dung"
      );
    }

    const cleanText = text
      .replace(
        /^```(?:json)?\s*/i,
        ""
      )
      .replace(/\s*```$/, "")
      .trim();

    let rawResult: unknown;

    try {
      rawResult = JSON.parse(
        cleanText
      );
    } catch {
      throw new AIError(
        502,
        "Gemini trả về JSON không hợp lệ"
      );
    }

    const parsed =
      schema.safeParse(rawResult);

    if (!parsed.success) {
      console.warn(
        "[AI] Invalid Gemini response:",
        parsed.error.issues.map(
          (issue) => ({
            path:
              issue.path.join("."),

            code: issue.code,
          })
        )
      );

      throw new AIError(
        502,
        "Kết quả phân tích AI " +
          "không đúng cấu trúc"
      );
    }

    console.info(
      "[AI] Gemini usage",
      {
        model: config.model,

        inputTokens:
          response.usageMetadata
            ?.promptTokenCount,

        outputTokens:
          response.usageMetadata
            ?.candidatesTokenCount,

        totalTokens:
          response.usageMetadata
            ?.totalTokenCount,
      }
    );

    return {
      data: parsed.data,

      model:
        response.modelVersion ??
        config.model,
    };
  } catch (error) {
    return handleGeminiError(error);
  }
}

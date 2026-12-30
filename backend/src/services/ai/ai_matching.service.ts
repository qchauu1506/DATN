
import type {
  HydratedDocument,
} from "mongoose";

import {
  AIMatching,
  type IAIMatching,
} from "../../models/ai-matching.model";

import { AIError } from "./ai_error";

import {
  generateGeminiJSON,
} from "./gemini.service";

import {
  MATCHING_PROMPT,
  MATCHING_PROMPT_VERSION,
} from "./ai_prompts";

import {
  matchingResultSchema,
} from "../../validators/ai_result.validator";

import {
  getCandidateAIContext,
  getRecruiterAIContext,
  requireRecruiterApplication,
  requireObjectId,
  type AIContext,
  type CandidateAIInput,
  type RecruiterAIInput,
} from "./ai_context.service";

import { predictMatching } from "./trained_model.service";
import { getTrainedModelConfig } from "../../config/ai.config";
// ======================================
// 1. CONSTANTS
// ======================================
// Primary AI Model
const AI_DISCLAIMER =
  "Kết quả AI chỉ mang tính tham khảo, " +
  "không thay thế đánh giá của con người " +
  "và không được sử dụng làm căn cứ duy nhất " +
  "để quyết định tuyển dụng.";

const DEFAULT_HISTORY_LIMIT = 20;
const MAX_HISTORY_LIMIT = 50;

type MatchingDocument =
  HydratedDocument<IAIMatching>;

interface MatchingCacheKey {
  userId: AIContext["userId"];
  role: AIContext["role"];
  jobId: AIContext["jobId"];

  applicationId?: AIContext["applicationId"];

  cvHash: string;
  jdHash: string;
  promptVersion: string;
}

// ======================================
// 2. ACTIVE REQUESTS
// ======================================

/**
 * Ngăn nhiều request giống nhau
 * gọi Gemini đồng thời trong cùng
 * một tiến trình Backend.
 */
const activeMatchings = new Map<
  string,
  Promise<MatchingDocument>
>();

// ======================================
// 3. FORMAT RESULT
// ======================================

const formatMatching = (
  record: MatchingDocument
) => {
  const result = {
    score: record.result.score,

    matchedCriteria:
      record.result.matchedCriteria,

    experienceAnalysis:
      record.result.experienceAnalysis,

    strengths:
      record.result.strengths,

    missingSkills:
      record.result.missingSkills,

    ...(record.role === "candidate"
      ? {
          recommendations:
            record.result.recommendations,
        }
      : {}),
  };

  return {
    id: String(record._id),

    role: record.role,

    jobId: String(record.jobId),
    jobTitle: record.jobTitle,

    cvId: record.cvId
      ? String(record.cvId)
      : null,

    applicationId: record.applicationId
      ? String(record.applicationId)
      : null,

    cvName: record.cvName,
    cvSource: record.cvSource,

    result,

    provider: "gemini" as const,
    model: record.model,

    createdAt: record.createdAt,

    disclaimer: AI_DISCLAIMER,
  };
};

// ======================================
// 4. BUILD CACHE KEY
// ======================================

const buildCacheKey = (
  context: AIContext
): MatchingCacheKey => {
  if (!context.cvHash) {
    throw new AIError(
      400,
      "Chưa có CV để phân tích"
    );
  }

  const key: MatchingCacheKey = {
    userId: context.userId,
    role: context.role,

    jobId: context.jobId,

    cvHash: context.cvHash,
    jdHash: context.jdHash,

    promptVersion:
      MATCHING_PROMPT_VERSION,
  };

  if (context.role === "recruiter") {
    if (!context.applicationId) {
      throw new AIError(
        400,
        "Thiếu hồ sơ ứng tuyển"
      );
    }

    key.applicationId =
      context.applicationId;
  }

  return key;
};

// ======================================
// 5. FIND CACHED RESULT
// ======================================

const findCachedMatching = async (
  key: MatchingCacheKey
): Promise<MatchingDocument | null> => {
  return AIMatching.findOne(key);
};

// ======================================
// 6. CHECK DUPLICATE KEY ERROR
// ======================================

const isDuplicateKeyError = (
  error: unknown
): boolean => {
  return (
    typeof error === "object" &&
    error !== null &&
    "code" in error &&
    error.code === 11000
  );
};

// ======================================
// 7. ANALYZE AND SAVE
// ======================================

const analyzeAndSave = async (
  context: AIContext,
  key: MatchingCacheKey
): Promise<MatchingDocument> => {
  if (
    !context.cvText ||
    !context.cvHash ||
    !context.cvName ||
    context.cvSource === "none"
  ) {
    throw new AIError(
      400,
      "Thông tin CV không hợp lệ"
    );
  }

  // Kiểm tra lại cache trước khi gọi AI.
  const cached =
    await findCachedMatching(key);

  if (cached) {
    return cached;
  }

 const response = await (async () => {

  const config = getTrainedModelConfig();

  // Chế độ sử dụng mô hình tự huấn luyện
  if (config.enabled) {

    const prediction = await predictMatching(
      context.jdText,
      context.cvText!
    );

    if (!prediction) {
      throw new AIError(
        503,
        "Recruitment AI chưa sẵn sàng hoặc kết quả không hợp lệ"
      );
    }

    return prediction;
  }

  return generateGeminiJSON(
    MATCHING_PROMPT,
    {
      role: context.role,
      jd: context.jdText,
      cv: context.cvText,
    },
    matchingResultSchema,
    {
      temperature: 0,
      seed: 42,
      maxOutputTokens: 8192,
    }
  );

})();

  const result = {
    ...response.data,

    // Recruiter không cần đề xuất
    // chỉnh sửa CV của ứng viên.
    recommendations:
      context.role === "candidate"
        ? response.data.recommendations
        : [],
  };

  // Kiểm tra lại quyền recruiter
  // sau khi Gemini xử lý xong.
  if (
    context.role === "recruiter" &&
    context.applicationId
  ) {
    await requireRecruiterApplication(
      String(context.userId),
      String(context.applicationId)
    );
  }

  try {
    return await AIMatching.create({
      ...key,

      jobTitle: context.jobTitle,

      cvId: context.cvId,
      applicationId: context.applicationId,

      cvName: context.cvName,
      cvSource: context.cvSource,

      result,

      model: response.model,
    });
  } catch (error) {
    // Nếu request khác đã lưu kết quả
    // cùng lúc, sử dụng kết quả đó.
    if (isDuplicateKeyError(error)) {
      const existing =
        await findCachedMatching(key);

      if (existing) {
        return existing;
      }
    }

    throw error;
  }
};

// ======================================
// 8. GET OR CREATE MATCHING
// ======================================

const getOrCreateMatching = async (
  context: AIContext
) => {
  const key = buildCacheKey(context);

  const cached =
    await findCachedMatching(key);

  if (cached) {
    return {
      success: true,

      message:
        "Đã có kết quả phân tích CV",

      cached: true,
      reusedRequest: false,

      data: formatMatching(cached),
    };
  }

  const requestKey = JSON.stringify(key);

  const running =
    activeMatchings.get(requestKey);

  // Nếu đang có request giống nhau,
  // chờ kết quả thay vì gọi Gemini lần nữa.
  if (running) {
    const record = await running;

    return {
      success: true,

      message:
        "Phân tích CV thành công",

      cached: false,
      reusedRequest: true,

      data: formatMatching(record),
    };
  }

  const task = analyzeAndSave(
    context,
    key
  );

  activeMatchings.set(
    requestKey,
    task
  );

  try {
    const record = await task;

    return {
      success: true,

      message:
        "Phân tích CV thành công",

      cached: false,
      reusedRequest: false,

      data: formatMatching(record),
    };
  } finally {
    if (
      activeMatchings.get(requestKey)
        === task
    ) {
      activeMatchings.delete(requestKey);
    }
  }
};

// ======================================
// 9. CANDIDATE MATCHING
// ======================================

export const analyzeCandidateMatching =
  async (
    candidateId: string,
    input: CandidateAIInput,
    file?: Express.Multer.File
  ) => {
    const context =
      await getCandidateAIContext(
        candidateId,
        input,
        file,
        true
      );

    return getOrCreateMatching(context);
  };

// ======================================
// 10. RECRUITER MATCHING
// ======================================

export const analyzeRecruiterMatching =
  async (
    recruiterId: string,
    input: RecruiterAIInput
  ) => {
    const context =
      await getRecruiterAIContext(
        recruiterId,
        input
      );

    return getOrCreateMatching(context);
  };

// ======================================
// 11. HISTORY PAGINATION
// ======================================

const normalizePagination = (
  page = 1,
  limit = DEFAULT_HISTORY_LIMIT
) => {
  const safePage =
    Number.isSafeInteger(page)
      ? Math.min(
          10000,
          Math.max(1, page)
        )
      : 1;

  const safeLimit =
    Number.isSafeInteger(limit)
      ? Math.min(
          MAX_HISTORY_LIMIT,
          Math.max(1, limit)
        )
      : DEFAULT_HISTORY_LIMIT;

  return {
    page: safePage,
    limit: safeLimit,
    skip: (safePage - 1) * safeLimit,
  };
};

// ======================================
// 12. FORMAT HISTORY ITEM
// ======================================

const formatHistoryItem = (
  record: MatchingDocument
) => ({
  id: String(record._id),

  jobId: String(record.jobId),
  jobTitle: record.jobTitle,

  cvName: record.cvName,
  cvSource: record.cvSource,

  score: record.result.score,

  createdAt: record.createdAt,
});

// ======================================
// 13. CANDIDATE HISTORY
// ======================================

export const getCandidateMatchingHistory =
  async (
    candidateId: string,
    jobId: string,
    page = 1,
    limit = DEFAULT_HISTORY_LIMIT
  ) => {
    const filter = {
      userId: requireObjectId(
        candidateId,
        "ID ứng viên"
      ),

      role: "candidate" as const,

      jobId: requireObjectId(
        jobId,
        "ID công việc"
      ),
    };

    const pagination =
      normalizePagination(page, limit);

    const [records, total] =
      await Promise.all([
        AIMatching.find(filter)
          .sort({
            createdAt: -1,
            _id: -1,
          })
          .skip(pagination.skip)
          .limit(pagination.limit),

        AIMatching.countDocuments(filter),
      ]);

    return {
      success: true,

      data: records.map(
        formatHistoryItem
      ),

      pagination: {
        page: pagination.page,
        limit: pagination.limit,
        total,

        totalPages: Math.ceil(
          total / pagination.limit
        ),
      },
    };
  };

// ======================================
// 14. RECRUITER HISTORY
// ======================================

export const getRecruiterMatchingHistory =
  async (
    recruiterId: string,
    applicationId: string,
    page = 1,
    limit = DEFAULT_HISTORY_LIMIT
  ) => {
    const {
      userId,
      application,
      job,
    } = await requireRecruiterApplication(
      recruiterId,
      applicationId
    );

    const filter = {
      userId,

      role: "recruiter" as const,

      jobId: job._id,

      applicationId: application._id,
    };

    const pagination =
      normalizePagination(page, limit);

    const [records, total] =
      await Promise.all([
        AIMatching.find(filter)
          .sort({
            createdAt: -1,
            _id: -1,
          })
          .skip(pagination.skip)
          .limit(pagination.limit),

        AIMatching.countDocuments(filter),
      ]);

    return {
      success: true,

      data: records.map(
        formatHistoryItem
      ),

      pagination: {
        page: pagination.page,
        limit: pagination.limit,
        total,

        totalPages: Math.ceil(
          total / pagination.limit
        ),
      },
    };
  };

// ======================================
// 15. MATCHING DETAIL
// ======================================

export const getMatchingDetail = async (
  userId: string,
  role: "candidate" | "recruiter",
  matchingId: string
) => {
  const record =
    await AIMatching.findOne({
      _id: requireObjectId(
        matchingId,
        "ID kết quả phân tích"
      ),

      userId: requireObjectId(
        userId,
        "ID người dùng"
      ),

      role,
    });

  if (!record) {
    throw new AIError(
      404,
      "Không tìm thấy kết quả phân tích"
    );
  }

  // Recruiter phải còn quyền truy cập
  // hồ sơ ứng tuyển tương ứng.
  if (role === "recruiter") {
    if (!record.applicationId) {
      throw new AIError(
        404,
        "Không tìm thấy hồ sơ ứng tuyển"
      );
    }

    const { job } =
      await requireRecruiterApplication(
        userId,
        String(record.applicationId)
      );

    if (
      String(job._id) !==
      String(record.jobId)
    ) {
      throw new AIError(
        404,
        "Không tìm thấy kết quả phân tích"
      );
    }
  }

  return {
    success: true,
    data: formatMatching(record),
  };
};

export { predictMatching };

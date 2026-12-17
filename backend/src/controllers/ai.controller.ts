
import type {
  Request,
  Response,
} from "express";

import { z } from "zod";

import {
  AIError,
} from "../services/ai/ai_error";

import {
  analyzeCandidateMatching,
  analyzeRecruiterMatching,
  getCandidateMatchingHistory,
  getRecruiterMatchingHistory,
  getMatchingDetail,
} from "../services/ai/ai_matching.service";

import {
  startCandidatePractice,
  startRecruiterPreparation,
  savePracticeAnswers,
  submitCandidatePractice,
  getCandidatePracticeHistory,
  getRecruiterPreparationHistory,
  getAIInterviewDetail,
} from "../services/ai/ai_interview.service";

import {
  candidateMatchingSchema,
  recruiterMatchingSchema,
  aiPaginationSchema,
  objectIdSchema,
} from "../validators/ai.validator";

import {
  startPracticeSchema,
  startPreparationSchema,
  savePracticeAnswersSchema,
  submitPracticeSchema,
  practiceHistorySchema,
} from "../validators/ai_interview.validator";

import {
  sendChatMessage,
  getChatHistory,
  getChatDetail,
  deleteChat,
} from "../services/ai/ai_chat.service";

import {
  sendChatMessageSchema,
  chatHistorySchema,
} from "../validators/ai_chat.validator";

import {
  generatePosterSchema,
  renderPosterSchema,
} from "../validators/ai_poster.validator";

import {
  generatePosterContent,
  preparePosterRenderData,
} from "../services/ai/ai_poster.service";

import {
  renderRecruitmentPoster,
} from "../services/ai/poster_renderer.service";

import {
  preparePosterSourceImage,
} from "../services/ai/poster_image.service";

// ======================================
// 1. COMMON HELPERS
// ======================================

const parseInput = <T>(
  schema: z.ZodType<T>,
  value: unknown
): T => {
  const parsed = schema.safeParse(value);

  if (!parsed.success) {
    throw new AIError(
      400,
      "Dữ liệu yêu cầu không hợp lệ"
    );
  }

  return parsed.data;
};

const requireAuth = (req: Request) => {
  const user = req.authUser;

  if (!user) {
    throw new AIError(
      401,
      "Bạn chưa đăng nhập"
    );
  }

  if (
    user.role !== "candidate" &&
    user.role !== "recruiter"
  ) {
    throw new AIError(
      403,
      "Bạn không có quyền sử dụng chức năng này"
    );
  }

  return {
    id: user.id,
    role: user.role,
  };
};

const getParam = (
  req: Request,
  name: string
): string => {
  return parseInput(
    objectIdSchema,
    req.params[name]
  );
};

const requireConsent = (
  consent: boolean
): void => {
  if (!consent) {
    throw new AIError(
      400,
      "Vui lòng xác nhận đồng ý sử dụng " +
        "dịch vụ AI để tiếp tục"
    );
  }
};

// ======================================
// 2. ERROR HANDLER
// ======================================

const handleError = (
  error: unknown,
  res: Response
): void => {
  if (res.headersSent || res.destroyed) {
    return;
  }

  if (error instanceof AIError) {
    if (error.statusCode === 429) {
      res.setHeader(
        "Retry-After",
        "60"
      );
    }

    res.status(
      error.statusCode
    ).json({
      success: false,

      message: error.message,
    });

    return;
  }

  // Không log CV, JD, câu trả lời,
  // API key hoặc kết quả Gemini.
  console.error(
    "[AI] Unexpected error:",
    error instanceof Error
      ? error.name
      : "UnknownError"
  );

  res.status(500).json({
    success: false,

    message: "Lỗi máy chủ nội bộ",
  });
};

// ======================================
// 3. REQUEST WRAPPER
// ======================================

type AIAction = (
  req: Request
) => Promise<unknown>;

const activeAIUsers = new Set<string>();

const handleRequest = (
  action: AIAction,
  expensive = false
) => {
  return async (
    req: Request,
    res: Response
  ): Promise<void> => {
    let lockedUserId:
      string | undefined;

    try {
      res.setHeader(
        "Cache-Control",
        "no-store"
      );

      const user = requireAuth(req);

      if (expensive) {
        if (
          activeAIUsers.has(user.id)
        ) {
          throw new AIError(
            429,
            "Bạn đang có một yêu cầu AI " +
              "được xử lý"
          );
        }

        activeAIUsers.add(user.id);

        lockedUserId = user.id;
      }

      const result = await action(req);

      if (
        !res.headersSent &&
        !res.destroyed
      ) {
        res.status(200).json(result);
      }
    } catch (error) {
      handleError(error, res);
    } finally {
      if (lockedUserId) {
        activeAIUsers.delete(
          lockedUserId
        );
      }
    }
  };
};

// ======================================
// 4. CANDIDATE MATCHING
// ======================================

export const candidateMatching =
  handleRequest(
    async (req) => {
      const user = requireAuth(req);

      const input = parseInput(
        candidateMatchingSchema,
        req.body
      );

      requireConsent(input.consent);

      return analyzeCandidateMatching(
        user.id,
        {
          jobId: input.jobId,
          cvId: input.cvId,
        },
        req.file
      );
    },
    true
  );

// ======================================
// 5. RECRUITER MATCHING
// ======================================

export const recruiterMatching =
  handleRequest(
    async (req) => {
      const user = requireAuth(req);

      const input = parseInput(
        recruiterMatchingSchema,
        req.body
      );

      requireConsent(input.consent);

      return analyzeRecruiterMatching(
        user.id,
        {
          applicationId:
            input.applicationId,
        }
      );
    },
    true
  );

// ======================================
// 6. CANDIDATE MATCHING HISTORY
// ======================================

export const candidateMatchingHistory =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const jobId = getParam(
      req,
      "jobId"
    );

    const pagination = parseInput(
      aiPaginationSchema,
      req.query
    );

    return getCandidateMatchingHistory(
      user.id,
      jobId,
      pagination.page,
      pagination.limit
    );
  });

// ======================================
// 7. RECRUITER MATCHING HISTORY
// ======================================

export const recruiterMatchingHistory =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const applicationId = getParam(
      req,
      "applicationId"
    );

    const pagination = parseInput(
      aiPaginationSchema,
      req.query
    );

    return getRecruiterMatchingHistory(
      user.id,
      applicationId,
      pagination.page,
      pagination.limit
    );
  });

// ======================================
// 8. MATCHING DETAIL
// ======================================

export const matchingDetail =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const matchingId = getParam(
      req,
      "matchingId"
    );

    return getMatchingDetail(
      user.id,
      user.role,
      matchingId
    );
  });

// ======================================
// 9. START CANDIDATE PRACTICE
// ======================================

export const practiceStart =
  handleRequest(
    async (req) => {
      const user = requireAuth(req);

      const input = parseInput(
        startPracticeSchema,
        req.body
      );

      requireConsent(input.consent);

      return startCandidatePractice(
        user.id,
        {
          jobId: input.jobId,
          cvId: input.cvId,
          forceNew: input.forceNew,
        },
        req.file
      );
    },
    true
  );

// ======================================
// 10. SAVE PRACTICE ANSWERS
// ======================================

export const practiceSaveAnswers =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const interviewId = getParam(
      req,
      "id"
    );

    const input = parseInput(
      savePracticeAnswersSchema,
      req.body
    );

    return savePracticeAnswers(
      user.id,
      interviewId,
      input.answers
    );
  });

// ======================================
// 11. SUBMIT PRACTICE
// ======================================

export const practiceSubmit =
  handleRequest(
    async (req) => {
      const user = requireAuth(req);

      const interviewId = getParam(
        req,
        "id"
      );

      const input = parseInput(
        submitPracticeSchema,
        req.body
      );

      requireConsent(input.consent);

      return submitCandidatePractice(
        user.id,
        interviewId,
        input.answers
      );
    },
    true
  );

// ======================================
// 12. CANDIDATE PRACTICE HISTORY
// ======================================

export const practiceHistory =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const input = parseInput(
      practiceHistorySchema,
      req.query
    );

    return getCandidatePracticeHistory(
      user.id,
      input.jobId,
      input.page,
      input.limit
    );
  });

// ======================================
// 13. START RECRUITER PREPARATION
// ======================================

export const preparationStart =
  handleRequest(
    async (req) => {
      const user = requireAuth(req);

      const input = parseInput(
        startPreparationSchema,
        req.body
      );

      requireConsent(input.consent);

      return startRecruiterPreparation(
        user.id,
        {
          applicationId:
            input.applicationId,

          forceNew:
            input.forceNew,
        }
      );
    },
    true
  );

// ======================================
// 14. RECRUITER PREPARATION HISTORY
// ======================================

export const preparationHistory =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const applicationId = getParam(
      req,
      "applicationId"
    );

    const pagination = parseInput(
      aiPaginationSchema,
      req.query
    );

    return getRecruiterPreparationHistory(
      user.id,
      applicationId,
      pagination.page,
      pagination.limit
    );
  });

// ======================================
// 15. INTERVIEW DETAIL
// ======================================

export const interviewDetail =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const interviewId = getParam(
      req,
      "id"
    );

    return getAIInterviewDetail(
      user.id,
      user.role,
      interviewId
    );
  });


// ======================================
// 16. SEND CHAT MESSAGE
// ======================================

export const chatSendMessage =
  handleRequest(
    async (req) => {
      const user = requireAuth(req);

      const input = parseInput(
        sendChatMessageSchema,
        req.body
      );

      return sendChatMessage(
        {
          userId: user.id,
          role: user.role,
        },
        input
      );
    },
    true
  );

// ======================================
// 17. CHAT HISTORY
// ======================================

export const chatHistory =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const pagination = parseInput(
      chatHistorySchema,
      req.query
    );

    return getChatHistory(
      {
        userId: user.id,
        role: user.role,
      },
      pagination.page,
      pagination.limit
    );
  });

// ======================================
// 18. CHAT DETAIL
// ======================================

export const chatDetail =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const chatId = getParam(
      req,
      "id"
    );

    return getChatDetail(
      {
        userId: user.id,
        role: user.role,
      },
      chatId
    );
  });

// ======================================
// 19. DELETE CHAT
// ======================================

export const chatDelete =
  handleRequest(async (req) => {
    const user = requireAuth(req);

    const chatId = getParam(
      req,
      "id"
    );

    return deleteChat(
      {
        userId: user.id,
        role: user.role,
      },
      chatId
    );
  });


  // ======================================
// AI POSTER - GENERATE CONTENT
// ======================================

export const posterGenerate =
  handleRequest(
    async (req) => {
      const user = requireAuth(req);

      if (user.role !== "recruiter") {
        throw new AIError(
          403,
          "Chỉ nhà tuyển dụng mới có quyền " +
            "tạo ảnh tuyển dụng"
        );
      }

      const input = parseInput(
        generatePosterSchema,
        req.body
      );

      return generatePosterContent(
        user.id,
        input
      );
    },
    true
  );


 
// ======================================
// AI POSTER - RENDER PNG
// ======================================

const activePosterRenderUsers =
  new Set<string>();

const MAX_CONCURRENT_POSTER_RENDERS = 3;


const readPosterRenderBody = (
  req: Request,
): unknown => {
  // Request JSON như phiên bản cũ.
  if (req.is("application/json")) {
    return req.body;
  }

  // Request có thể chứa ảnh quảng bá.
  if (req.is("multipart/form-data")) {
    const payload = req.body?.payload;

    if (
      typeof payload !== "string" ||
      payload.trim().length === 0
    ) {
      throw new AIError(
        400,
        "Thiếu dữ liệu thiết kế poster.",
      );
    }

    try {
      return JSON.parse(payload);
    } catch {
      throw new AIError(
        400,
        "Dữ liệu thiết kế poster không hợp lệ.",
      );
    }
  }

  throw new AIError(
    415,
    "Định dạng dữ liệu không được hỗ trợ.",
  );
};



export const posterRender = async (
  req: Request,
  res: Response,
): Promise<void> => {
  let lockedUserId: string | undefined;

  try {
    res.setHeader(
      "Cache-Control",
      "no-store",
    );

    const user = requireAuth(req);

    if (user.role !== "recruiter") {
      throw new AIError(
        403,
        "Chỉ nhà tuyển dụng mới có quyền " +
          "tạo ảnh tuyển dụng.",
      );
    }

    const body = readPosterRenderBody(req);

    const input = parseInput(
      renderPosterSchema,
      body,
    );

    if (
      activePosterRenderUsers.has(user.id)
    ) {
      throw new AIError(
        429,
        "Ảnh tuyển dụng đang được tạo. " +
          "Vui lòng chờ trong giây lát.",
      );
    }

    if (
      activePosterRenderUsers.size >=
      MAX_CONCURRENT_POSTER_RENDERS
    ) {
      throw new AIError(
        429,
        "Hệ thống đang xử lý nhiều yêu cầu. " +
          "Vui lòng thử lại sau.",
      );
    }

    activePosterRenderUsers.add(user.id);

    lockedUserId = user.id;

    const sourceImage =
      input.design.imagePlacement === "none"
        ? null
        : await preparePosterSourceImage(
            req.file,
          );

    const renderData =
      await preparePosterRenderData(
        user.id,
        input,
        sourceImage,
      );

    const result =
      await renderRecruitmentPoster(
        renderData,
      );

    if (
      res.headersSent ||
      res.destroyed
    ) {
      return;
    }

    res.setHeader(
      "Content-Type",
      result.mimeType,
    );

    res.setHeader(
      "Content-Length",
      result.buffer.length,
    );

    res.setHeader(
      "Content-Disposition",
      `inline; filename="${result.fileName}"`,
    );

    res.setHeader(
      "X-Poster-Width",
      String(result.width),
    );

    res.setHeader(
      "X-Poster-Height",
      String(result.height),
    );

    res.setHeader(
      "X-Content-Type-Options",
      "nosniff",
    );

    res.setHeader(
      "Access-Control-Expose-Headers",
      [
        "Content-Disposition",
        "X-Poster-Width",
        "X-Poster-Height",
      ].join(", "),
    );

    res.status(200).send(result.buffer);
  } catch (error) {
    handleError(error, res);
  } finally {
    if (lockedUserId) {
      activePosterRenderUsers.delete(
        lockedUserId,
      );
    }
  }
};

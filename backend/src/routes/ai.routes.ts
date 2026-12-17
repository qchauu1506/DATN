
import {
  Router,
  type Request,
  type Response,
  type NextFunction,
} from "express";

import rateLimit from "express-rate-limit";

import multer from "multer";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  MAX_AI_CV_BYTES,
} from "../services/ai/cv-reader.service";

import {
  candidateMatching,
  recruiterMatching,
  candidateMatchingHistory,
  recruiterMatchingHistory,
  matchingDetail,

  practiceStart,
  practiceSaveAnswers,
  practiceSubmit,
  practiceHistory,

  preparationStart,
  preparationHistory,

  interviewDetail,

  // Chatbot
  chatSendMessage,
  chatHistory,
  chatDetail,
  chatDelete,
//poster generate
  posterGenerate,
  posterRender,
} from "../controllers/ai.controller";
const router = Router();

import {
  MAX_POSTER_SOURCE_BYTES,
  POSTER_IMAGE_MIME_TYPES,
} from "../services/ai/poster_image.service";

// ======================================
// 1. RATE LIMIT
// ======================================

// Áp dụng cho các API có khả năng
// gọi Gemini.
const aiGenerationLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,

  limit: 15,

  standardHeaders: "draft-8",

  legacyHeaders: false,

  keyGenerator: (req) =>
    req.authUser!.id,

  message: {
    success: false,

    message:
      "Bạn đã sử dụng quá nhiều lượt AI. " +
      "Vui lòng thử lại sau.",
  },
});

// Áp dụng cho lịch sử và chi tiết.
const aiReadLimiter = rateLimit({
  windowMs: 60 * 1000,

  limit: 120,

  standardHeaders: "draft-8",

  legacyHeaders: false,

  keyGenerator: (req) =>
    req.authUser!.id,

  message: {
    success: false,

    message:
      "Bạn đang gửi quá nhiều yêu cầu.",
  },
});

// Lưu nháp không gọi Gemini.
const aiDraftLimiter = rateLimit({
  windowMs: 60 * 1000,

  limit: 60,

  standardHeaders: "draft-8",

  legacyHeaders: false,

  keyGenerator: (req) =>
    req.authUser!.id,

  message: {
    success: false,

    message:
      "Bạn đang lưu câu trả lời quá nhanh.",
  },

  
});

// ======================================
// POSTER RENDER RATE LIMITER
// ======================================

const aiPosterRenderLimiter = rateLimit({
  windowMs: 60 * 1000,

  limit: 15,

  standardHeaders: true,

  legacyHeaders: false,

  keyGenerator: (req) => {
    return req.authUser!.id;
  },

  handler: (_req, res) => {
    res.status(429).json({
      success: false,

      message:
        "Bạn đã tạo quá nhiều ảnh trong " +
        "thời gian ngắn. Vui lòng thử lại sau.",
    });
  },
});

// ======================================
// 2. CV UPLOAD CONFIGURATION
// ======================================

const upload = multer({
  storage: multer.memoryStorage(),

  limits: {
    fileSize: MAX_AI_CV_BYTES,

    files: 1,

    fields: 5,

    parts: 6,

    fieldSize: 2048,
  },

  fileFilter: (_req, file, callback) => {
    const name =
      file.originalname.toLowerCase();

    const isPDF =
      name.endsWith(".pdf");

    const isDOCX =
      name.endsWith(".docx");

    if (!isPDF && !isDOCX) {
      callback(
        new Error(
          "Chỉ hỗ trợ file PDF và DOCX"
        )
      );

      return;
    }

    callback(null, true);
  },
});

// ======================================
// 3. OPTIONAL MULTIPART UPLOAD
// ======================================

const optionalCVUpload = (
  req: Request,
  res: Response,
  next: NextFunction
): void => {
  // Nếu dùng CV có sẵn,
  // request có thể là JSON.
  if (
    !req.is("multipart/form-data")
  ) {
    if (!req.is("application/json")) {
      res.status(415).json({
        success: false,

        message:
          "Định dạng request không được hỗ trợ",
      });

      return;
    }

    next();
    return;
  }

  upload.single("cv")(
    req,
    res,
    (error: unknown) => {
      if (!error) {
        next();
        return;
      }

      if (
        error instanceof
        multer.MulterError
      ) {
        if (
          error.code ===
          "LIMIT_FILE_SIZE"
        ) {
          res.status(413).json({
            success: false,

            message:
              "Dung lượng CV không được " +
              "vượt quá 5 MB",
          });

          return;
        }

        res.status(400).json({
          success: false,

          message:
            "Dữ liệu tải CV không hợp lệ",
        });

        return;
      }

      res.status(400).json({
        success: false,

        message:
          "Không thể tải CV. " +
          "Chỉ hỗ trợ PDF và DOCX.",
      });
    }
  );
};

const requirePosterJSON = (
  req: Request,
  res: Response,
  next: NextFunction
): void => {
  if (!req.is("application/json")) {
    res.status(415).json({
      success: false,

      message:
        "API tạo poster chỉ hỗ trợ " +
        "định dạng application/json",
    });

    return;
  }

  next();
};


const posterImageUpload = multer({
  storage: multer.memoryStorage(),

  limits: {
    fileSize: MAX_POSTER_SOURCE_BYTES,
    files: 1,
    fields: 1,
    parts: 2,
    fieldSize: 100 * 1024,
    fieldNameSize: 100,
  },

  fileFilter: (_req, file, callback) => {
    const allowed =
      POSTER_IMAGE_MIME_TYPES.some(
        (mime) => mime === file.mimetype,
      );

    if (!allowed) {
      callback(
        new Error(
          "Chỉ hỗ trợ ảnh JPG, PNG hoặc WebP.",
        ),
      );

      return;
    }

    callback(null, true);
  },
});


const receivePosterRenderRequest = (
  req: Request,
  res: Response,
  next: NextFunction,
): void => {
  if (req.is("application/json")) {
    next();
    return;
  }

  if (!req.is("multipart/form-data")) {
    res.status(415).json({
      success: false,
      message:
        "Định dạng dữ liệu không được hỗ trợ.",
    });

    return;
  }

  posterImageUpload.single("image")(
    req,
    res,
    (error: unknown) => {
      if (!error) {
        next();
        return;
      }

      if (
        error instanceof multer.MulterError
      ) {
        if (
          error.code === "LIMIT_FILE_SIZE" ||
          error.code === "LIMIT_FIELD_VALUE"
        ) {
          res.status(413).json({
            success: false,
            message:
              "Ảnh hoặc dữ liệu thiết kế " +
              "vượt quá dung lượng cho phép.",
          });

          return;
        }

        res.status(400).json({
          success: false,
          message:
            "Dữ liệu ảnh quảng bá không hợp lệ.",
        });

        return;
      }

      res.status(400).json({
        success: false,
        message:
          "Không thể tiếp nhận ảnh quảng bá. " +
          "Chỉ hỗ trợ JPG, PNG hoặc WebP.",
      });
    },
  );
};

// ======================================
// 4. COMMON RESPONSE HEADERS
// ======================================

router.use((_req, res, next) => {
  res.setHeader(
    "Cache-Control",
    "no-store"
  );

  next();
});

// ======================================
// 5. MATCHING - CANDIDATE
// ======================================

router.post(
  "/matching/candidate",

  authenticate,

  authorizeRoles("candidate"),

  aiGenerationLimiter,

  optionalCVUpload,

  candidateMatching
);

router.get(
  "/matching/candidate/history/:jobId",

  authenticate,

  authorizeRoles("candidate"),

  aiReadLimiter,

  candidateMatchingHistory
);

// ======================================
// 6. MATCHING - RECRUITER
// ======================================

router.post(
  "/matching/recruiter",

  authenticate,

  authorizeRoles("recruiter"),

  aiGenerationLimiter,

  recruiterMatching
);

router.get(
  "/matching/recruiter/history/:applicationId",

  authenticate,

  authorizeRoles("recruiter"),

  aiReadLimiter,

  recruiterMatchingHistory
);

// ======================================
// 7. MATCHING - DETAIL
// ======================================

router.get(
  "/matching/detail/:matchingId",

  authenticate,

  authorizeRoles(
    "candidate",
    "recruiter"
  ),

  aiReadLimiter,

  matchingDetail
);

// ======================================
// 8. INTERVIEW - CANDIDATE
// ======================================

router.post(
  "/interview/practice/start",

  authenticate,

  authorizeRoles("candidate"),

  aiGenerationLimiter,

  optionalCVUpload,

  practiceStart
);

router.patch(
  "/interview/practice/:id/answers",

  authenticate,

  authorizeRoles("candidate"),

  aiDraftLimiter,

  practiceSaveAnswers
);

router.post(
  "/interview/practice/:id/submit",

  authenticate,

  authorizeRoles("candidate"),

  aiGenerationLimiter,

  practiceSubmit
);

router.get(
  "/interview/practice/history",

  authenticate,

  authorizeRoles("candidate"),

  aiReadLimiter,

  practiceHistory
);

// ======================================
// 9. INTERVIEW - RECRUITER
// ======================================

router.post(
  "/interview/preparation/start",

  authenticate,

  authorizeRoles("recruiter"),

  aiGenerationLimiter,

  preparationStart
);

router.get(
  "/interview/preparation/history/:applicationId",

  authenticate,

  authorizeRoles("recruiter"),

  aiReadLimiter,

  preparationHistory
);

// ======================================
// 10. INTERVIEW - DETAIL
// ======================================

router.get(
  "/interview/detail/:id",

  authenticate,

  authorizeRoles(
    "candidate",
    "recruiter"
  ),

  aiReadLimiter,

  interviewDetail
);



// ======================================
// 11. CHATBOT - SEND MESSAGE
// ======================================

router.post(
  "/chat/message",

  authenticate,

  authorizeRoles(
    "candidate",
    "recruiter"
  ),

  aiGenerationLimiter,

  chatSendMessage
);

// ======================================
// 12. CHATBOT - HISTORY
// ======================================

router.get(
  "/chat/history",

  authenticate,

  authorizeRoles(
    "candidate",
    "recruiter"
  ),

  aiReadLimiter,

  chatHistory
);

// ======================================
// 13. CHATBOT - DETAIL
// ======================================

router.get(
  "/chat/:id",

  authenticate,

  authorizeRoles(
    "candidate",
    "recruiter"
  ),

  aiReadLimiter,

  chatDetail
);

// ======================================
// 14. CHATBOT - DELETE
// ======================================

router.delete(
  "/chat/:id",

  authenticate,

  authorizeRoles(
    "candidate",
    "recruiter"
  ),

  aiDraftLimiter,

  chatDelete
);


// ======================================
// AI RECRUITMENT POSTER
// ======================================

// Generate poster content using Gemini.

router.post(
  "/poster/generate",

  authenticate,

  authorizeRoles("recruiter"),

  aiGenerationLimiter,

  requirePosterJSON,

  posterGenerate
);

// Render recruitment poster to PNG.

router.post(
  "/poster/render",
  authenticate,
  authorizeRoles("recruiter"),
  aiPosterRenderLimiter,
  receivePosterRenderRequest,
  posterRender,
);

export default router;


import { Router } from "express";
import type { RequestHandler } from "express";

import multer from "multer";
import { rateLimit } from "express-rate-limit";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  uploadCV,
  listCVs,
  getCV,
  downloadCV,
  renameCV,
  removeCV,
} from "../controllers/cv.controller";

const router = Router();

// ==================================
// CẤU HÌNH UPLOAD
// ==================================

const MAX_FILE_SIZE = 5 * 1024 * 1024;

const upload = multer({
  storage: multer.memoryStorage(),

  limits: {
    fileSize: MAX_FILE_SIZE,
    files: 1,
    fields: 1,
    parts: 2,
    fieldSize: 1024,
  },

  fileFilter: (_req, file, cb) => {
    const isPDF =
      file.mimetype === "application/pdf" &&
      file.originalname.toLowerCase().endsWith(".pdf");

    if (!isPDF) {
      cb(new Error("Chỉ chấp nhận file PDF"));
      return;
    }

    cb(null, true);
  },
});

// Giới hạn số request upload theo IP
const uploadLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: {
    success: false,
    message:
      "Bạn tải file lên quá nhiều lần. Vui lòng thử lại sau.",
  },
});

// Xử lý lỗi từ Multer
const parsePDF: RequestHandler = (req, res, next) => {
  upload.single("file")(req, res, (error: unknown) => {
    if (error instanceof multer.MulterError) {
      const status =
        error.code === "LIMIT_FILE_SIZE" ? 413 : 400;

      res.status(status).json({
        success: false,
        message:
          error.code === "LIMIT_FILE_SIZE"
            ? "File PDF không được vượt quá 5 MB"
            : "Yêu cầu tải file không hợp lệ",
      });
      return;
    }

    if (error) {
      res.status(400).json({
        success: false,
        message:
          error instanceof Error
            ? error.message
            : "Không thể tải file",
      });
      return;
    }

    next();
  });
};

// ==================================
// PHÂN QUYỀN
// ==================================

router.use(authenticate);
router.use(authorizeRoles("candidate"));

// ==================================
// ROUTES
// ==================================

// Tải CV mới lên
router.post(
  "/",
  uploadLimiter,
  parsePDF,
  uploadCV
);

// Danh sách CV
router.get("/", listCVs);

// Tải PDF về
router.get("/:id/download", downloadCV);

// Thông tin CV
router.get("/:id", getCV);

// Đổi tên CV
router.patch("/:id", renameCV);

// Xóa CV
router.delete("/:id", removeCV);

export default router;

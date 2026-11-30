
import { Router } from "express";
import { rateLimit } from "express-rate-limit";

import {
  register,
  login,
  getMe,
} from "../controllers/auth.controller";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

const router = Router();

// Giới hạn số lần đăng nhập
const loginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: {
    success: false,
    message:
      "Bạn đã thử đăng nhập quá nhiều lần. Vui lòng thử lại sau 15 phút.",
  },
});

// API công khai
router.post("/register", register);
router.post("/login", loginLimiter, login);

// API yêu cầu đăng nhập
router.get("/me", authenticate, getMe);

// =======================================
// ROUTES TẠM ĐỂ KIỂM THỬ PHÂN QUYỀN
// Sẽ xóa khi xây dựng module nghiệp vụ
// =======================================

router.get(
  "/test/candidate",
  authenticate,
  authorizeRoles("candidate"),
  (_req, res) => {
    res.json({
      success: true,
      message: "Bạn có quyền Candidate",
    });
  }
);

router.get(
  "/test/recruiter",
  authenticate,
  authorizeRoles("recruiter"),
  (_req, res) => {
    res.json({
      success: true,
      message: "Bạn có quyền Recruiter",
    });
  }
);

router.get(
  "/test/admin",
  authenticate,
  authorizeRoles("admin"),
  (_req, res) => {
    res.json({
      success: true,
      message: "Bạn có quyền Admin",
    });
  }
);

export default router;

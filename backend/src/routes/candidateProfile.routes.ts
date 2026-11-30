
import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  create,
  getMine,
  updateMine,
} from "../controllers/candidateProfile.controller";

const router = Router();

// Tất cả API đều yêu cầu:
// 1. Đã đăng nhập
// 2. Có vai trò Candidate
router.use(authenticate);
router.use(authorizeRoles("candidate"));

// Tạo hồ sơ ứng viên
router.post("/", create);

// Xem hồ sơ của mình
router.get("/me", getMine);

// Cập nhật hồ sơ
router.patch("/me", updateMine);

export default router;

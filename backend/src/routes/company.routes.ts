import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  create,
  getMine,
  updateMine,
} from "../controllers/company.controller";

const router = Router();

// Bắt buộc đăng nhập
router.use(authenticate);

// Chỉ Recruiter được quản lý công ty
router.use(authorizeRoles("recruiter"));

// Tạo hồ sơ công ty
router.post("/", create);

// Xem công ty của mình
router.get("/me", getMine);

// Cập nhật công ty của mình
router.patch("/me", updateMine);

export default router;
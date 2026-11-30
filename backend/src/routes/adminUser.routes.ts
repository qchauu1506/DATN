
import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  listUsers,
  getUserDetail,
  changeUserStatus,
} from "../controllers/adminUser.controller";

const router = Router();

// ======================================
// CHỈ ADMIN ĐƯỢC PHÉP TRUY CẬP
// ======================================

router.use(authenticate);
router.use(authorizeRoles("admin"));

// Danh sách người dùng
router.get("/users", listUsers);

// Chi tiết tài khoản
router.get("/users/:id", getUserDetail);

// Khóa hoặc mở khóa tài khoản
router.patch(
  "/users/:id/status",
  changeUserStatus
);

export default router;

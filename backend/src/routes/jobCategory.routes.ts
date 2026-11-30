
import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  getCategories,
  getAllCategories,
  createCategory,
  updateCategory,
} from "../controllers/jobCategory.controller";

const router = Router();

// Công khai: tất cả người dùng có thể xem
router.get("/", getCategories);

// Các chức năng quản lý chỉ dành cho Admin
router.get(
  "/manage",
  authenticate,
  authorizeRoles("admin"),
  getAllCategories
);

router.post(
  "/",
  authenticate,
  authorizeRoles("admin"),
  createCategory
);

router.patch(
  "/:id",
  authenticate,
  authorizeRoles("admin"),
  updateCategory
);

export default router;

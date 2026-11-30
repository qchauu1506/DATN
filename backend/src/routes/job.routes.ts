
import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  create,
  getMine,
  getMineById,
  update,
  publish,
  close,
  removeDraft,
  getPublicList,
  getPublicDetail,
} from "../controllers/job.controller";

const router = Router();

// ======================================
// API CÔNG KHAI
// ======================================

// Danh sách việc làm
router.get("/", getPublicList);

// ======================================
// API DÀNH CHO RECRUITER
// ======================================

const recruiterOnly = [
  authenticate,
  authorizeRoles("recruiter"),
];

// Danh sách tin của Recruiter
router.get("/mine", recruiterOnly, getMine);

// Xem chi tiết tin của Recruiter
router.get("/mine/:id", recruiterOnly, getMineById);

// Tạo bản nháp
router.post("/", recruiterOnly, create);

// Sửa tin
router.patch("/:id", recruiterOnly, update);

// Xuất bản tin
router.patch("/:id/publish", recruiterOnly, publish);

// Đóng tin
router.patch("/:id/close", recruiterOnly, close);

// Xóa bản nháp
router.delete("/:id", recruiterOnly, removeDraft);

// ======================================
// CHI TIẾT VIỆC LÀM CÔNG KHAI
// ======================================

// Đặt cuối cùng để tránh nhầm với /mine
router.get("/:id", getPublicDetail);

export default router;

import { Router } from "express";
import type { Request, Response } from "express";
import jobMediaRoutes from "./jobMedia.routes";
import { JobMedia } from "../models/jobMedia.model";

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

// Ảnh tùy chọn của tin tuyển dụng.
router.use(jobMediaRoutes);

// ======================================
// API CÔNG KHAI
// ======================================
router.get("/", getPublicList);

// ======================================
// API DÀNH CHO RECRUITER
// ======================================
const recruiterOnly = [authenticate, authorizeRoles("recruiter")];

router.get("/mine", recruiterOnly, getMine);
router.get("/mine/:id", recruiterOnly, getMineById);
router.post("/", recruiterOnly, create);
router.patch("/:id", recruiterOnly, update);

// Dùng cho cả đăng nháp lẫn đăng lại tin đã đóng.
// Quy tắc cụ thể nằm ở service.publishJob().
router.patch("/:id/publish", recruiterOnly, publish);
router.patch("/:id/close", recruiterOnly, close);
router.delete("/:id", recruiterOnly, async (req: Request, res: Response): Promise<void> => {
  await removeDraft(req, res);
  // Chỉ dọn ảnh sau khi xóa bản nháp thành công.
  if (res.statusCode >= 200 && res.statusCode < 300 && typeof req.params.id === "string") {
    try { await JobMedia.deleteOne({ jobId: req.params.id }); }
    catch (error) { console.error("Cleanup deleted job cover:", error); }
  }
});

// Đặt cuối cùng để tránh nhầm với /mine.
router.get("/:id", getPublicDetail);

export default router;

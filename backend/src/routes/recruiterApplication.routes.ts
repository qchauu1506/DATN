import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  listApplications,
  getApplicationDetail,
  downloadApplicantCV,
  updateApplicationStatus,
} from "../controllers/recruiterApplication.controller";

const router = Router();

// Tất cả API chỉ dành cho Recruiter
router.use(authenticate);
router.use(authorizeRoles("recruiter"));

// Danh sách hồ sơ ứng tuyển
router.get("/", listApplications);

// Tải CV đã nộp
router.get("/:id/cv", downloadApplicantCV);

// Chi tiết đơn ứng tuyển
router.get("/:id", getApplicationDetail);

// Cập nhật trạng thái ứng tuyển
router.patch(
  "/:id/status",
  updateApplicationStatus
);

export default router;

import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  submitReport,
  listMyReports,
  listAdminReports,
  adminReportDetail,
  changeReportStatus,
} from "../controllers/report.controller";

// ======================================
// CANDIDATE VÀ RECRUITER
// ======================================

export const reportRoutes = Router();

reportRoutes.use(authenticate);

reportRoutes.use(
  authorizeRoles("candidate", "recruiter")
);

// Gửi báo cáo
reportRoutes.post("/", submitReport);

// Xem báo cáo của mình
reportRoutes.get("/me", listMyReports);

// ======================================
// ADMIN
// ======================================

export const adminReportRoutes = Router();

adminReportRoutes.use(authenticate);
adminReportRoutes.use(authorizeRoles("admin"));

// Xem danh sách tất cả báo cáo
adminReportRoutes.get(
  "/reports",
  listAdminReports
);

// Chi tiết báo cáo
adminReportRoutes.get(
  "/reports/:id",
  adminReportDetail
);

// Cập nhật trạng thái xử lý
adminReportRoutes.patch(
  "/reports/:id/status",
  changeReportStatus
);


import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  adminListCompanies,
  adminCompanyDetail,
  adminChangeCompanyStatus,
  adminListJobs,
  adminJobDetail,
  adminCloseJob,
  adminListCategories,
  adminCreateCategory,
  adminUpdateCategory,
} from "../controllers/adminModeration.controller";

const router = Router();

// Chỉ tài khoản Admin được phép truy cập
router.use(authenticate);
router.use(authorizeRoles("admin"));

// ======================================
// QUẢN LÝ CÔNG TY
// ======================================

router.get("/companies", adminListCompanies);

router.get(
  "/companies/:id",
  adminCompanyDetail
);

router.patch(
  "/companies/:id/status",
  adminChangeCompanyStatus
);

// ======================================
// KIỂM DUYỆT TIN TUYỂN DỤNG
// ======================================

router.get("/jobs", adminListJobs);

router.get("/jobs/:id", adminJobDetail);

router.patch(
  "/jobs/:id/close",
  adminCloseJob
);

// ======================================
// QUẢN LÝ DANH MỤC
// ======================================

router.get(
  "/categories",
  adminListCategories
);

router.post(
  "/categories",
  adminCreateCategory
);

router.patch(
  "/categories/:id",
  adminUpdateCategory
);

export default router;

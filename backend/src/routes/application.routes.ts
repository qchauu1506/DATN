
import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  submitApplication,
  listMyApplications,
  detailMyApplication,
  downloadApplicationCV,
  withdrawApplication,
} from "../controllers/application.controller";

const router = Router();

// Chỉ Candidate được phép ứng tuyển
router.use(authenticate);
router.use(authorizeRoles("candidate"));

// Nộp đơn
router.post("/", submitApplication);

// Danh sách ứng tuyển của mình
router.get("/me", listMyApplications);

// Tải bản CV đã nộp
router.get("/me/:id/cv", downloadApplicationCV);

// Chi tiết đơn
router.get("/me/:id", detailMyApplication);

// Rút đơn
router.patch(
  "/me/:id/withdraw",
  withdrawApplication
);

export default router;

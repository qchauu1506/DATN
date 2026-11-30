
import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  create,
  listRecruiter,
  detailRecruiter,
  listCandidate,
  detailCandidate,
  reschedule,
  cancel,
  complete,
} from "../controllers/interview.controller";

const router = Router();

// Tất cả API đều yêu cầu đăng nhập
router.use(authenticate);

// ======================================
// RECRUITER
// ======================================

router.post(
  "/recruiter",
  authorizeRoles("recruiter"),
  create
);

router.get(
  "/recruiter",
  authorizeRoles("recruiter"),
  listRecruiter
);

router.get(
  "/recruiter/:id",
  authorizeRoles("recruiter"),
  detailRecruiter
);

router.patch(
  "/recruiter/:id",
  authorizeRoles("recruiter"),
  reschedule
);

router.patch(
  "/recruiter/:id/cancel",
  authorizeRoles("recruiter"),
  cancel
);

router.patch(
  "/recruiter/:id/complete",
  authorizeRoles("recruiter"),
  complete
);

// ======================================
// CANDIDATE
// ======================================

router.get(
  "/me",
  authorizeRoles("candidate"),
  listCandidate
);

router.get(
  "/me/:id",
  authorizeRoles("candidate"),
  detailCandidate
);

export default router;

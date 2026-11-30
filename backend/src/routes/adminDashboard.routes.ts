
import { Router } from "express";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import {
  dashboard,
} from "../controllers/adminDashboard.controller";

const router = Router();

router.use(authenticate);
router.use(authorizeRoles("admin"));

router.get("/dashboard", dashboard);

export default router;

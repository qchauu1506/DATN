
import { Router } from "express";
import { rateLimit } from "express-rate-limit";
import { registerAvatarRoutes } from "./avatar.routes";

import {
  updateProfile,
  changePassword,
} from "../controllers/account.controller";

import {
  authenticate,
} from "../middlewares/auth.middleware";

const router = Router();

// Mọi API quản lý tài khoản đều cần JWT
router.use(authenticate);

// Giới hạn số lần yêu cầu đổi mật khẩu
const passwordLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 5,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: {
    success: false,
    message:
      "Quá nhiều yêu cầu đổi mật khẩu. Vui lòng thử lại sau.",
  },
});

// Cập nhật họ và tên
router.patch("/me", updateProfile);

// Đổi mật khẩu
router.patch(
  "/change-password",
  passwordLimiter,
  changePassword
);

registerAvatarRoutes(
  router,
  authenticate,
  (req) => req.authUser?.id
);


export default router;

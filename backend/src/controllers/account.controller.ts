
import type { Request, Response } from "express";

import {
  updateProfileSchema,
  changePasswordSchema,
} from "../validators/account.validator";

import {
  updateMyProfile,
  changeMyPassword,
  AccountUnavailableError,
  IncorrectCurrentPasswordError,
  SamePasswordError,
  PasswordChangeConflictError,
} from "../services/account.service";

// ==================================
// CẬP NHẬT HỌ TÊN
// ==================================

export const updateProfile = async (
  req: Request,
  res: Response
): Promise<void> => {
  const result = updateProfileSchema.safeParse(
    req.body
  );

  if (!result.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu không hợp lệ",
      errors: result.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  if (!req.authUser) {
    res.status(401).json({
      success: false,
      message: "Vui lòng đăng nhập",
    });
    return;
  }

  try {
    const user = await updateMyProfile(
      req.authUser.id,
      result.data
    );

    res.status(200).json({
      success: true,
      message: "Cập nhật thông tin thành công",
      data: { user },
    });
  } catch (error) {
    if (error instanceof AccountUnavailableError) {
      res.status(403).json({
        success: false,
        message: error.message,
      });
      return;
    }

    console.error("Update profile error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};

// ==================================
// ĐỔI MẬT KHẨU
// ==================================

export const changePassword = async (
  req: Request,
  res: Response
): Promise<void> => {
  const result = changePasswordSchema.safeParse(
    req.body
  );

  if (!result.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu không hợp lệ",
      errors: result.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  if (!req.authUser) {
    res.status(401).json({
      success: false,
      message: "Vui lòng đăng nhập",
    });
    return;
  }

  try {
    const data = await changeMyPassword(
      req.authUser.id,
      result.data
    );

    res.status(200).json({
      success: true,
      message: "Đổi mật khẩu thành công",
      data,
    });
  } catch (error) {
    if (
      error instanceof IncorrectCurrentPasswordError ||
      error instanceof SamePasswordError
    ) {
      res.status(400).json({
        success: false,
        message: error.message,
      });
      return;
    }

    if (error instanceof PasswordChangeConflictError) {
      res.status(409).json({
        success: false,
        message: error.message,
      });
      return;
    }

    if (error instanceof AccountUnavailableError) {
      res.status(403).json({
        success: false,
        message: error.message,
      });
      return;
    }

    console.error("Change password error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};

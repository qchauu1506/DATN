
import type { Request, Response } from "express";

import {
  registerSchema,
  loginSchema,
} from "../validators/auth.validator";

import {
  registerUser,
  loginUser,
  EmailAlreadyExistsError,
  InvalidCredentialsError,
  SuspendedAccountError,
} from "../services/auth.service";

// ==============================
// CONTROLLER ĐĂNG KÝ
// ==============================

export const register = async (
  req: Request,
  res: Response
): Promise<void> => {
  const result = registerSchema.safeParse(req.body);

  if (!result.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu đăng ký không hợp lệ",
      errors: result.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  try {
    const user = await registerUser(result.data);

    res.status(201).json({
      success: true,
      message: "Đăng ký tài khoản thành công",
      data: { user },
    });
  } catch (error) {
    const isDuplicateKey =
      typeof error === "object" &&
      error !== null &&
      "code" in error &&
      error.code === 11000;

    if (
      error instanceof EmailAlreadyExistsError ||
      isDuplicateKey
    ) {
      res.status(409).json({
        success: false,
        message: "Email đã được sử dụng",
      });
      return;
    }

    console.error("Register error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ. Vui lòng thử lại sau.",
    });
  }
};

// ==============================
// CONTROLLER ĐĂNG NHẬP
// ==============================

export const login = async (
  req: Request,
  res: Response
): Promise<void> => {
  // 1. Kiểm tra dữ liệu đầu vào
  const result = loginSchema.safeParse(req.body);

  if (!result.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu đăng nhập không hợp lệ",
      errors: result.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  try {
    // 2. Xác thực tài khoản
    const data = await loginUser(result.data);

    // 3. Đăng nhập thành công
    res.status(200).json({
      success: true,
      message: "Đăng nhập thành công",
      data,
    });
  } catch (error) {
    // Email hoặc mật khẩu không đúng
    if (error instanceof InvalidCredentialsError) {
      res.status(401).json({
        success: false,
        message: error.message,
      });
      return;
    }

    // Tài khoản bị khóa
    if (error instanceof SuspendedAccountError) {
      res.status(403).json({
        success: false,
        message: error.message,
      });
      return;
    }

    console.error("Login error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ. Vui lòng thử lại sau.",
    });
  }
};
export const getMe = (
  req: Request,
  res: Response
): void => {
  const user = req.authUser;

  if (!user) {
    res.status(401).json({
      success: false,
      message: "Vui lòng đăng nhập",
    });
    return;
  }

  res.status(200).json({
    success: true,
    message: "Lấy thông tin tài khoản thành công",
    data: {
      user,
    },
  });
};


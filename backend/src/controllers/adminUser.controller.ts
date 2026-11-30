
import type { Request, Response } from "express";

import {
  adminUserQuerySchema,
  updateUserStatusSchema,
} from "../validators/adminUser.validator";

import {
  AdminUserError,
  getAdminUsers,
  getAdminUserDetail,
  updateAdminUserStatus,
} from "../services/adminUser.service";

// ======================================
// XỬ LÝ LỖI
// ======================================

const handleError = (
  res: Response,
  error: unknown
): void => {
  if (error instanceof AdminUserError) {
    res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
    return;
  }

  console.error("Admin user error:", error);

  res.status(500).json({
    success: false,
    message: "Lỗi máy chủ",
  });
};

// ======================================
// KIỂM TRA ID NGƯỜI DÙNG
// ======================================

const getUserId = (
  req: Request,
  res: Response
): string | null => {
  const id = req.params.id;

  if (
    typeof id !== "string" ||
    !/^[a-fA-F0-9]{24}$/.test(id)
  ) {
    res.status(400).json({
      success: false,
      message: "ID tài khoản không hợp lệ",
    });

    return null;
  }

  return id;
};

// ======================================
// 1. DANH SÁCH NGƯỜI DÙNG
// ======================================

export const listUsers = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = adminUserQuerySchema.safeParse(
    req.query
  );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Tham số tìm kiếm không hợp lệ",
      errors: parsed.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  try {
    const data = await getAdminUsers(parsed.data);

    res.status(200).json({
      success: true,
      message: "Lấy danh sách người dùng thành công",
      data,
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 2. XEM CHI TIẾT TÀI KHOẢN
// ======================================

export const getUserDetail = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getUserId(req, res);
  if (!id) return;

  try {
    const user = await getAdminUserDetail(id);

    res.status(200).json({
      success: true,
      message: "Lấy thông tin tài khoản thành công",
      data: { user },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 3. KHÓA / MỞ KHÓA TÀI KHOẢN
// ======================================

export const changeUserStatus = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getUserId(req, res);
  if (!id) return;

  const parsed = updateUserStatusSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Trạng thái tài khoản không hợp lệ",
    });
    return;
  }

  try {
    const user = await updateAdminUserStatus(
      req.authUser!.id,
      id,
      parsed.data
    );

    res.status(200).json({
      success: true,
      message:
        parsed.data.status === "suspended"
          ? "Khóa tài khoản thành công"
          : "Mở khóa tài khoản thành công",
      data: { user },
    });
  } catch (error) {
    handleError(res, error);
  }
};


import type { Request, Response } from "express";

import {
  createCandidateProfileSchema,
  updateCandidateProfileSchema,
} from "../validators/candidateProfile.validator";

import {
  createCandidateProfile,
  getMyCandidateProfile,
  updateMyCandidateProfile,
  ProfileError,
} from "../services/candidateProfile.service";

// ===================================
// XỬ LÝ LỖI
// ===================================

const handleError = (
  res: Response,
  error: unknown
): void => {
  if (error instanceof ProfileError) {
    res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
    return;
  }

  // Lỗi trùng userId từ MongoDB
  const isDuplicateKey =
    typeof error === "object" &&
    error !== null &&
    "code" in error &&
    error.code === 11000;

  if (isDuplicateKey) {
    res.status(409).json({
      success: false,
      message: "Bạn đã có hồ sơ ứng viên",
    });
    return;
  }

  console.error("Candidate profile error:", error);

  res.status(500).json({
    success: false,
    message: "Lỗi máy chủ",
  });
};

// ===================================
// 1. TẠO HỒ SƠ
// ===================================

export const create = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed =
    createCandidateProfileSchema.safeParse(req.body);

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu hồ sơ không hợp lệ",
      errors: parsed.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  try {
    const profile = await createCandidateProfile(
      req.authUser!.id,
      parsed.data
    );

    res.status(201).json({
      success: true,
      message: "Tạo hồ sơ ứng viên thành công",
      data: { profile },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ===================================
// 2. XEM HỒ SƠ
// ===================================

export const getMine = async (
  req: Request,
  res: Response
): Promise<void> => {
  try {
    const profile = await getMyCandidateProfile(
      req.authUser!.id
    );

    res.status(200).json({
      success: true,
      message: "Lấy hồ sơ ứng viên thành công",
      data: { profile },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ===================================
// 3. CẬP NHẬT HỒ SƠ
// ===================================

export const updateMine = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed =
    updateCandidateProfileSchema.safeParse(req.body);

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu cập nhật không hợp lệ",
      errors: parsed.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  try {
    const profile = await updateMyCandidateProfile(
      req.authUser!.id,
      parsed.data
    );

    res.status(200).json({
      success: true,
      message: "Cập nhật hồ sơ ứng viên thành công",
      data: { profile },
    });
  } catch (error) {
    handleError(res, error);
  }
};

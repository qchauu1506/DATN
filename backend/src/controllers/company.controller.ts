import type { Request, Response } from "express";

import {
  createCompanySchema,
  updateCompanySchema,
} from "../validators/company.validator";

import {
  createCompany,
  getMyCompany,
  updateMyCompany,
  CompanyAlreadyExistsError,
  CompanyNotFoundError,
} from "../services/company.service";

// ================================
// TẠO CÔNG TY
// ================================

export const create = async (
  req: Request,
  res: Response
): Promise<void> => {
  const result = createCompanySchema.safeParse(
    req.body
  );

  if (!result.success) {
    res.status(400).json({
      success: false,
      message: "Thông tin công ty không hợp lệ",
      errors: result.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  try {
    const company = await createCompany(
      req.authUser!.id,
      result.data
    );

    res.status(201).json({
      success: true,
      message: "Tạo hồ sơ công ty thành công",
      data: { company },
    });
  } catch (error) {
    const duplicateKey =
      typeof error === "object" &&
      error !== null &&
      "code" in error &&
      error.code === 11000;

    if (
      error instanceof CompanyAlreadyExistsError ||
      duplicateKey
    ) {
      res.status(409).json({
        success: false,
        message: "Bạn đã có hồ sơ công ty",
      });
      return;
    }

    console.error("Create company error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};

// ================================
// XEM CÔNG TY CỦA MÌNH
// ================================

export const getMine = async (
  req: Request,
  res: Response
): Promise<void> => {
  try {
    const company = await getMyCompany(
      req.authUser!.id
    );

    res.status(200).json({
      success: true,
      message: "Lấy thông tin công ty thành công",
      data: { company },
    });
  } catch (error) {
    if (error instanceof CompanyNotFoundError) {
      res.status(404).json({
        success: false,
        message: error.message,
      });
      return;
    }

    console.error("Get company error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};

// ================================
// CẬP NHẬT CÔNG TY
// ================================

export const updateMine = async (
  req: Request,
  res: Response
): Promise<void> => {
  const result = updateCompanySchema.safeParse(
    req.body
  );

  if (!result.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu cập nhật không hợp lệ",
      errors: result.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  try {
    const company = await updateMyCompany(
      req.authUser!.id,
      result.data
    );

    res.status(200).json({
      success: true,
      message: "Cập nhật công ty thành công",
      data: { company },
    });
  } catch (error) {
    if (error instanceof CompanyNotFoundError) {
      res.status(404).json({
        success: false,
        message: error.message,
      });
      return;
    }

    console.error("Update company error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};

import type { Request, Response } from "express";

import {
  createReportSchema,
  reportPaginationSchema,
  adminReportQuerySchema,
  updateReportStatusSchema,
} from "../validators/report.validator";

import {
  ReportError,
  createReport,
  getMyReports,
  getAdminReports,
  getAdminReportDetail,
  updateAdminReportStatus,
} from "../services/report.service";

// ======================================
// XỬ LÝ LỖI
// ======================================

const handleError = (
  res: Response,
  error: unknown
): void => {
  if (error instanceof ReportError) {
    res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
    return;
  }

  console.error("Report API error:", error);

  res.status(500).json({
    success: false,
    message: "Lỗi máy chủ",
  });
};

// ======================================
// KIỂM TRA ID
// ======================================

const getReportId = (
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
      message: "ID báo cáo không hợp lệ",
    });
    return null;
  }

  return id;
};

// ======================================
// 1. NGƯỜI DÙNG GỬI BÁO CÁO
// ======================================

export const submitReport = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = createReportSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu báo cáo không hợp lệ",
      errors: parsed.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  try {
    const report = await createReport(
      req.authUser!.id,
      parsed.data
    );

    res.status(201).json({
      success: true,
      message: "Gửi báo cáo thành công",
      data: { report },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 2. NGƯỜI DÙNG XEM BÁO CÁO
// ======================================

export const listMyReports = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = reportPaginationSchema.safeParse(
    req.query
  );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Tham số phân trang không hợp lệ",
    });
    return;
  }

  try {
    const data = await getMyReports(
      req.authUser!.id,
      parsed.data
    );

    res.status(200).json({
      success: true,
      message: "Lấy báo cáo của bạn thành công",
      data,
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 3. ADMIN XEM DANH SÁCH BÁO CÁO
// ======================================

export const listAdminReports = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = adminReportQuerySchema.safeParse(
    req.query
  );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Tham số tìm kiếm không hợp lệ",
    });
    return;
  }

  try {
    const data = await getAdminReports(
      parsed.data
    );

    res.status(200).json({
      success: true,
      message: "Lấy danh sách báo cáo thành công",
      data,
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 4. ADMIN XEM CHI TIẾT
// ======================================

export const adminReportDetail = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getReportId(req, res);
  if (!id) return;

  try {
    const report = await getAdminReportDetail(id);

    res.status(200).json({
      success: true,
      message: "Lấy chi tiết báo cáo thành công",
      data: { report },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 5. ADMIN CẬP NHẬT TRẠNG THÁI
// ======================================

export const changeReportStatus = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getReportId(req, res);
  if (!id) return;

  const parsed = updateReportStatusSchema.safeParse(
    req.body
  );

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
    const report = await updateAdminReportStatus(
      req.authUser!.id,
      id,
      parsed.data
    );

    res.status(200).json({
      success: true,
      message: "Cập nhật báo cáo thành công",
      data: { report },
    });
  } catch (error) {
    handleError(res, error);
  }
};

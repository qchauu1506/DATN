import type { Request, Response } from "express";

import {
  recruiterApplicationQuerySchema,
  updateApplicationStatusSchema,
} from "../validators/recruiterApplication.validator";

import {
  RecruiterApplicationError,
  getRecruiterApplications,
  getRecruiterApplicationDetail,
  findOwnedApplication,
  updateRecruiterApplicationStatus,
} from "../services/recruiterApplication.service";

import { getCVBucket } from "../services/cv.service";

// ======================================
// HÀM XỬ LÝ LỖI
// ======================================

const handleError = (
  res: Response,
  error: unknown
): void => {
  if (res.headersSent) {
    res.destroy(
      error instanceof Error ? error : undefined
    );
    return;
  }

  if (error instanceof RecruiterApplicationError) {
    res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
    return;
  }

  console.error(
    "Recruiter application error:",
    error
  );

  res.status(500).json({
    success: false,
    message: "Lỗi máy chủ. Vui lòng thử lại sau.",
  });
};

// Kiểm tra MongoDB ObjectId
const getApplicationId = (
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
      message: "ID đơn ứng tuyển không hợp lệ",
    });
    return null;
  }

  return id;
};

// ======================================
// 1. DANH SÁCH ĐƠN ỨNG TUYỂN
// ======================================

export const listApplications = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed =
    recruiterApplicationQuerySchema.safeParse(
      req.query
    );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Tham số tìm kiếm không hợp lệ",
      errors: parsed.error.issues,
    });
    return;
  }

  try {
    const data = await getRecruiterApplications(
      req.authUser!.id,
      parsed.data
    );

    res.status(200).json({
      success: true,
      message: "Lấy danh sách ứng viên thành công",
      data,
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 2. XEM CHI TIẾT ĐƠN
// ======================================

export const getApplicationDetail = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getApplicationId(req, res);
  if (!id) return;

  try {
    const application =
      await getRecruiterApplicationDetail(
        req.authUser!.id,
        id
      );

    res.status(200).json({
      success: true,
      message: "Lấy chi tiết ứng viên thành công",
      data: { application },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 3. TẢI CV ỨNG VIÊN ĐÃ NỘP
// ======================================

export const downloadApplicantCV = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getApplicationId(req, res);
  if (!id) return;

  try {
    // Xác minh quyền sở hữu trước khi tải CV
    const application = await findOwnedApplication(
      req.authUser!.id,
      id
    );

    const bucket = getCVBucket();

    // Kiểm tra file PDF trong GridFS
    const file = await bucket
      .find({
        _id: application.cvSnapshotFileId,
      })
      .limit(1)
      .next();

    if (!file) {
      throw new RecruiterApplicationError(
        404,
        "Không tìm thấy file CV đã nộp"
      );
    }

    const downloadStream =
      bucket.openDownloadStream(
        application.cvSnapshotFileId
      );

    res.setHeader(
      "Content-Type",
      "application/pdf"
    );

    res.setHeader(
      "Content-Disposition",
      `attachment; filename="applicant-${id}.pdf"`
    );

    res.setHeader(
      "Content-Length",
      String(file.length)
    );

    res.setHeader(
      "Cache-Control",
      "private, no-store"
    );

    res.setHeader(
      "X-Content-Type-Options",
      "nosniff"
    );

    downloadStream.on("error", (error) => {
      console.error("Download applicant CV error:", error);

      if (!res.headersSent) {
        res.removeHeader("Content-Length");
        res.removeHeader("Content-Disposition");
        res.removeHeader("Content-Type");

        res.status(500).json({
          success: false,
          message: "Không thể đọc file CV",
        });
      } else {
        res.destroy(error);
      }
    });

    res.on("close", () => {
      if (!res.writableEnded) {
        downloadStream.destroy();
      }
    });

    downloadStream.pipe(res);
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 4. CẬP NHẬT TRẠNG THÁI
// ======================================

export const updateApplicationStatus = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getApplicationId(req, res);
  if (!id) return;

  const parsed =
    updateApplicationStatusSchema.safeParse(
      req.body
    );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Trạng thái cập nhật không hợp lệ",
      errors: parsed.error.issues,
    });
    return;
  }

  try {
    const application =
      await updateRecruiterApplicationStatus(
        req.authUser!.id,
        id,
        parsed.data
      );

    res.status(200).json({
      success: true,
      message: "Cập nhật trạng thái thành công",
      data: { application },
    });
  } catch (error) {
    handleError(res, error);
  }
};
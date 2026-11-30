
import type { Request, Response } from "express";

import {
  createApplicationSchema,
  applicationPaginationSchema,
} from "../validators/application.validator";

import {
  ApplicationError,
  createApplication,
  getMyApplications,
  getMyApplication,
  findMyApplication,
  withdrawMyApplication,
} from "../services/application.service";

import { getCVBucket } from "../services/cv.service";

// ======================================
// HÀM HỖ TRỢ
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

  if (error instanceof ApplicationError) {
    res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
    return;
  }

  console.error("Application API error:", error);

  res.status(500).json({
    success: false,
    message: "Lỗi máy chủ. Vui lòng thử lại sau.",
  });
};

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
// 1. NỘP ĐƠN ỨNG TUYỂN
// ======================================

export const submitApplication = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = createApplicationSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu ứng tuyển không hợp lệ",
      errors: parsed.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  try {
    const application = await createApplication(
      req.authUser!.id,
      parsed.data
    );

    res.status(201).json({
      success: true,
      message: "Ứng tuyển thành công",
      data: { application },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 2. DANH SÁCH ĐƠN CỦA MÌNH
// ======================================

export const listMyApplications = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = applicationPaginationSchema.safeParse(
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
    const data = await getMyApplications(
      req.authUser!.id,
      parsed.data
    );

    res.status(200).json({
      success: true,
      message: "Lấy danh sách ứng tuyển thành công",
      data,
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 3. CHI TIẾT ĐƠN ỨNG TUYỂN
// ======================================

export const detailMyApplication = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getApplicationId(req, res);
  if (!id) return;

  try {
    const application = await getMyApplication(
      req.authUser!.id,
      id
    );

    res.status(200).json({
      success: true,
      data: { application },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// 4. TẢI BẢN CV ĐÃ NỘP
// ======================================

export const downloadApplicationCV = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getApplicationId(req, res);
  if (!id) return;

  try {
    const application = await findMyApplication(
      req.authUser!.id,
      id
    );

    const bucket = getCVBucket();

    // Kiểm tra bản sao còn tồn tại
    const file = await bucket
      .find({ _id: application.cvSnapshotFileId })
      .limit(1)
      .next();

    if (!file) {
      throw new ApplicationError(
        404,
        "Không tìm thấy bản CV đã nộp"
      );
    }

    const downloadStream = bucket.openDownloadStream(
      application.cvSnapshotFileId
    );

    res.setHeader(
      "Content-Type",
      "application/pdf"
    );

    res.setHeader(
      "Content-Disposition",
      `attachment; filename="application-${id}.pdf"`
    );

    res.setHeader(
      "Content-Length",
      String(file.length)
    );

    res.setHeader(
      "Cache-Control",
      "private, no-store"
    );

    downloadStream.on("error", (error) => {
      console.error(
        "Application CV download error:",
        error
      );

      if (!res.headersSent) {
        res.removeHeader("Content-Length");
        res.removeHeader("Content-Disposition");
        res.removeHeader("Content-Type");

        res.status(500).json({
          success: false,
          message: "Không thể tải CV đã nộp",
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
// 5. RÚT ĐƠN ỨNG TUYỂN
// ======================================

export const withdrawApplication = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getApplicationId(req, res);
  if (!id) return;

  try {
    const application = await withdrawMyApplication(
      req.authUser!.id,
      id
    );

    res.status(200).json({
      success: true,
      message: "Rút đơn ứng tuyển thành công",
      data: { application },
    });
  } catch (error) {
    handleError(res, error);
  }
};

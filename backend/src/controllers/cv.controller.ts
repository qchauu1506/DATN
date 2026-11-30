
import type {
  Request,
  Response,
} from "express";

import { isValidObjectId } from "mongoose";

import {
  createCVSchema,
  updateCVSchema,
} from "../validators/cv.validator";

import {
  CVError,
  createCV,
  getMyCVs,
  getMyCV,
  findMyCV,
  updateMyCV,
  deleteMyCV,
  getCVBucket,
} from "../services/cv.service";

// ==================================
// XỬ LÝ LỖI
// ==================================

const handleError = (
  res: Response,
  error: unknown
): void => {
  if (error instanceof CVError) {
    res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
    return;
  }

  console.error("CV API error:", error);

  if (!res.headersSent) {
    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};

// Kiểm tra ID trong URL
const getCVId = (
  req: Request,
  res: Response
): string | null => {
  const id = req.params.id;

  if (
    typeof id !== "string" ||
    !/^[a-fA-F0-9]{24}$/.test(id) ||
    !isValidObjectId(id)
  ) {
    res.status(400).json({
      success: false,
      message: "ID CV không hợp lệ",
    });
    return null;
  }

  return id;
};

// ==================================
// 1. TẢI CV LÊN
// ==================================

export const uploadCV = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = createCVSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Tên CV không hợp lệ",
      errors: parsed.error.issues.map((issue) => ({
        field: issue.path.join("."),
        message: issue.message,
      })),
    });
    return;
  }

  const file = req.file;

  if (!file) {
    res.status(400).json({
      success: false,
      message: "Vui lòng chọn file PDF",
    });
    return;
  }

  // Kiểm tra dấu hiệu PDF thực tế
  // Không chỉ tin vào đuôi file hoặc MIME
  const startsWithPDF =
    file.buffer.subarray(0, 5).toString("ascii") ===
    "%PDF-";

  const tail = file.buffer
    .subarray(-2048)
    .toString("latin1");

  const hasEOF = tail.includes("%%EOF");

  if (!startsWithPDF || !hasEOF) {
    res.status(400).json({
      success: false,
      message: "Nội dung file PDF không hợp lệ",
    });
    return;
  }

  try {
    const cv = await createCV(
      req.authUser!.id,
      parsed.data,
      file
    );

    res.status(201).json({
      success: true,
      message: "Tải CV lên thành công",
      data: { cv },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ==================================
// 2. DANH SÁCH CV
// ==================================

export const listCVs = async (
  req: Request,
  res: Response
): Promise<void> => {
  try {
    const cvs = await getMyCVs(
      req.authUser!.id
    );

    res.status(200).json({
      success: true,
      message: "Lấy danh sách CV thành công",
      data: { cvs },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ==================================
// 3. XEM THÔNG TIN CV
// ==================================

export const getCV = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getCVId(req, res);
  if (!id) return;

  try {
    const cv = await getMyCV(
      req.authUser!.id,
      id
    );

    res.status(200).json({
      success: true,
      data: { cv },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ==================================
// 4. ĐỔI TÊN CV
// ==================================

export const renameCV = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getCVId(req, res);
  if (!id) return;

  const parsed = updateCVSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu không hợp lệ",
    });
    return;
  }

  try {
    const cv = await updateMyCV(
      req.authUser!.id,
      id,
      parsed.data
    );

    res.status(200).json({
      success: true,
      message: "Đổi tên CV thành công",
      data: { cv },
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ==================================
// 5. TẢI PDF VỀ
// ==================================

export const downloadCV = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getCVId(req, res);
  if (!id) return;

  try {
    // Xác minh quyền sở hữu trước khi mở file
    const cv = await findMyCV(
      req.authUser!.id,
      id
    );

    const downloadStream =
      getCVBucket().openDownloadStream(
        cv.fileId
      );

    // Không tạo đường dẫn file công khai
    res.setHeader(
      "Content-Type",
      "application/pdf"
    );

    res.setHeader(
      "Content-Disposition",
      `attachment; filename="cv-${id}.pdf"`
    );

    res.setHeader(
      "Content-Length",
      String(cv.fileSize)
    );

    res.setHeader(
      "Cache-Control",
      "private, no-store"
    );

    downloadStream.on("error", (error) => {
      console.error(
        "CV download error:",
        error
      );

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

    // Nếu người dùng hủy tải, đóng luồng đọc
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

// ==================================
// 6. XÓA CV
// ==================================

export const removeCV = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getCVId(req, res);
  if (!id) return;

  try {
    await deleteMyCV(
      req.authUser!.id,
      id
    );

    res.status(200).json({
      success: true,
      message: "Xóa CV thành công",
    });
  } catch (error) {
    handleError(res, error);
  }
};

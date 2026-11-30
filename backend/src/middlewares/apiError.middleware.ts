
import type {
  Request,
  Response,
  NextFunction,
} from "express";

// ======================================
// LỖI KHÔNG TÌM THẤY API
// ======================================

export const apiNotFound = (
  _req: Request,
  res: Response
): void => {
  res.status(404).json({
    success: false,
    message: "API không tồn tại",
  });
};

// ======================================
// CẤU TRÚC LỖI HTTP
// ======================================

interface HttpError {
  status?: number;
  statusCode?: number;
  type?: string;
  message?: string;
}

// ======================================
// MIDDLEWARE XỬ LÝ LỖI CHUNG
// ======================================

export const apiErrorHandler = (
  error: unknown,
  _req: Request,
  res: Response,
  next: NextFunction
): void => {
  // Nếu response đã được gửi thì
  // chuyển lỗi cho Express xử lý.
  if (res.headersSent) {
    next(error);
    return;
  }

  const err = error as HttpError;

  // JSON gửi lên không đúng định dạng
  if (err.type === "entity.parse.failed") {
    res.status(400).json({
      success: false,
      message: "Dữ liệu JSON không hợp lệ",
    });
    return;
  }

  // Dữ liệu gửi lên quá lớn
  if (err.type === "entity.too.large") {
    res.status(413).json({
      success: false,
      message: "Dữ liệu gửi lên vượt quá giới hạn",
    });
    return;
  }

  const status = err.status ?? err.statusCode;

  // Trả lỗi phía client nhưng không tiết lộ
  // thông tin nội bộ của hệ thống.
  if (
    typeof status === "number" &&
    status >= 400 &&
    status < 500
  ) {
    res.status(status).json({
      success: false,
      message: "Yêu cầu không hợp lệ",
    });
    return;
  }

  console.error("Unhandled API error:", error);

  // Không trả stack trace cho client
  res.status(500).json({
    success: false,
    message: "Lỗi máy chủ nội bộ",
  });
};

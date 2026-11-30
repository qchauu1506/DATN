
import { rateLimit } from "express-rate-limit";

// ======================================
// CẤU HÌNH MÔI TRƯỜNG
// ======================================

const isProduction =
  process.env.NODE_ENV === "production";

// ======================================
// 1. GIỚI HẠN ĐĂNG NHẬP
// ======================================

// Development:
// Tối đa 5 lần đăng nhập thất bại/phút/IP.
//
// Production:
// Tối đa 10 lần đăng nhập thất bại
// trong 15 phút/IP.

export const loginLimiter = rateLimit({
  windowMs: isProduction
    ? 15 * 60 * 1000
    : 60 * 1000,

  limit: isProduction ? 10 : 5,

  standardHeaders: true,
  legacyHeaders: false,

  // Không tính các lần đăng nhập thành công
  skipSuccessfulRequests: true,

  message: {
    success: false,
    message:
      "Bạn đã thử đăng nhập quá nhiều lần. Vui lòng thử lại sau.",
  },
});

// ======================================
// 2. GIỚI HẠN ĐĂNG KÝ
// ======================================

// Giới hạn số yêu cầu đăng ký từ cùng IP.
// Development: 20 yêu cầu/giờ.
// Production: 10 yêu cầu/giờ.

export const registerLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,

  limit: isProduction ? 10 : 20,

  standardHeaders: true,
  legacyHeaders: false,

  message: {
    success: false,
    message:
      "Bạn đã gửi quá nhiều yêu cầu đăng ký. Vui lòng thử lại sau.",
  },
});

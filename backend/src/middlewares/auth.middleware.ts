
import type { RequestHandler } from "express";
import jwt from "jsonwebtoken";
import mongoose from "mongoose";

import { User } from "../models/user.model";
import type { UserRole } from "../models/user.model";
import { getJwtSecret } from "../utils/token";

// ==================================
// XÁC THỰC JWT
// ==================================

export const authenticate: RequestHandler = async (
  req,
  res,
  next
) => {
  const authorization = req.headers.authorization ?? "";
  const match = /^Bearer\s+(\S+)$/i.exec(authorization);

  if (!match) {
    res.status(401).json({
      success: false,
      message: "Vui lòng đăng nhập để tiếp tục",
    });
    return;
  }

  const token = match[1];

  let secret: string;

  try {
    secret = getJwtSecret();
  } catch (error) {
    console.error("JWT configuration error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi cấu hình máy chủ",
    });
    return;
  }

  let userId: string;
  let tokenVersion: number;

  try {
    const decoded = jwt.verify(token, secret, {
      algorithms: ["HS256"],
      issuer: "recruitment-app",
      audience: "recruitment-client",
    });

    if (
      typeof decoded === "string" ||
      typeof decoded.sub !== "string" ||
      !mongoose.isValidObjectId(decoded.sub) ||
      typeof decoded.tokenVersion !== "number" ||
      !Number.isSafeInteger(decoded.tokenVersion) ||
      decoded.tokenVersion < 0
    ) {
      res.status(401).json({
        success: false,
        message: "Token không hợp lệ",
      });
      return;
    }

    userId = decoded.sub;
    tokenVersion = decoded.tokenVersion;
  } catch {
    res.status(401).json({
      success: false,
      message: "Token không hợp lệ hoặc đã hết hạn",
    });
    return;
  }

  try {
    const user = await User.findById(userId);

    if (!user) {
      res.status(401).json({
        success: false,
        message: "Tài khoản không còn tồn tại",
      });
      return;
    }

    if (user.status !== "active") {
      res.status(403).json({
        success: false,
        message: "Tài khoản đã bị khóa",
      });
      return;
    }

    // Kiểm tra phiên bản JWT
    if ((user.tokenVersion ?? 0) !== tokenVersion) {
      res.status(401).json({
        success: false,
        message:
          "Phiên đăng nhập không còn hiệu lực. Vui lòng đăng nhập lại.",
      });
      return;
    }

    req.authUser = {
      id: String(user._id),
      fullName: user.fullName,
      email: user.email,
      role: user.role,
      status: user.status,
    };

    next();
  } catch (error) {
    console.error("Authentication error:", error);

    res.status(500).json({
      success: false,
      message: "Không thể xác thực tài khoản",
    });
  }
};

// ==================================
// PHÂN QUYỀN
// ==================================

export const authorizeRoles = (
  ...allowedRoles: UserRole[]
): RequestHandler => {
  return (req, res, next) => {
    const user = req.authUser;

    if (!user) {
      res.status(401).json({
        success: false,
        message: "Vui lòng đăng nhập",
      });
      return;
    }

    if (!allowedRoles.includes(user.role)) {
      res.status(403).json({
        success: false,
        message:
          "Bạn không có quyền truy cập chức năng này",
      });
      return;
    }

    next();
  };
};

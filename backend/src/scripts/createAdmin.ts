
import "dotenv/config";

import mongoose from "mongoose";
import bcrypt from "bcryptjs";

import { User } from "../models/user.model";
import { connectDatabase } from "../config/database";

// ======================================
// KIỂM TRA THÔNG TIN ADMIN
// ======================================

const getAdminInput = () => {
  const fullName =
    process.env.ADMIN_FULL_NAME?.trim() ?? "";

  const email =
    process.env.ADMIN_EMAIL?.trim().toLowerCase() ?? "";

  const password =
    process.env.ADMIN_PASSWORD ?? "";

  if (fullName.length < 2 || fullName.length > 100) {
    throw new Error(
      "ADMIN_FULL_NAME phải có từ 2 đến 100 ký tự"
    );
  }

  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new Error("ADMIN_EMAIL không hợp lệ");
  }

  if (
    password.length < 12 ||
    Buffer.byteLength(password, "utf8") > 72
  ) {
    throw new Error(
      "Mật khẩu Admin phải có ít nhất 12 ký tự và không vượt quá 72 byte"
    );
  }

  return { fullName, email, password };
};

// ======================================
// TẠO TÀI KHOẢN ADMIN
// ======================================

const createAdmin = async () => {
  const { fullName, email, password } =
    getAdminInput();

  await connectDatabase();

  // Không ghi đè hoặc nâng quyền tài khoản đã có
  const existingUser = await User.findOne({
    email,
  }).select("_id");

  if (existingUser) {
    throw new Error(
      "Email đã tồn tại. Không thể tạo Admin bằng email này"
    );
  }

  const passwordHash = await bcrypt.hash(
    password,
    12
  );

  const admin = await User.create({
    fullName,
    email,
    passwordHash,
    role: "admin",
    status: "active",
    tokenVersion: 0,
  });

  console.log("Tạo tài khoản Admin thành công!");
  console.log("Admin ID:", String(admin._id));
  console.log("Email:", admin.email);
  console.log("Role:", admin.role);
};

// ======================================
// CHẠY SCRIPT VÀ ĐÓNG KẾT NỐI
// ======================================

const main = async () => {
  try {
    await createAdmin();
  } catch (error) {
    console.error(
      "Không thể tạo Admin:",
      error instanceof Error
        ? error.message
        : "Lỗi không xác định"
    );

    process.exitCode = 1;
  } finally {
    await mongoose.disconnect();
  }
};

void main();

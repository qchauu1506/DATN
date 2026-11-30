
import { hash, compare } from "bcryptjs";
import { User } from "../models/user.model";

import type {
  RegisterInput,
  LoginInput,
} from "../validators/auth.validator";

import { createAccessToken } from "../utils/token";

// ========================================
// CÁC LỚP LỖI NGHIỆP VỤ
// ========================================

// Email đã tồn tại
export class EmailAlreadyExistsError extends Error {
  constructor() {
    super("Email đã được sử dụng");
    this.name = "EmailAlreadyExistsError";
  }
}

// Email hoặc mật khẩu không chính xác
export class InvalidCredentialsError extends Error {
  constructor() {
    super("Email hoặc mật khẩu không chính xác");
    this.name = "InvalidCredentialsError";
  }
}

// Tài khoản bị khóa
export class SuspendedAccountError extends Error {
  constructor() {
    super("Tài khoản đã bị khóa");
    this.name = "SuspendedAccountError";
  }
}

// ========================================
// 1. ĐĂNG KÝ TÀI KHOẢN
// ========================================

export const registerUser = async (
  input: RegisterInput
) => {
  // Kiểm tra email đã tồn tại hay chưa
  const existingUser = await User.exists({
    email: input.email,
  });

  if (existingUser) {
    throw new EmailAlreadyExistsError();
  }

  // Băm mật khẩu
  const passwordHash = await hash(input.password, 12);

  // Tạo tài khoản trong MongoDB
  const user = await User.create({
    fullName: input.fullName,
    email: input.email,
    passwordHash,
    role: input.role,
    status: "active",
    tokenVersion: 0,
  });

  // Không trả về mật khẩu hoặc passwordHash
  return {
    id: String(user._id),
    fullName: user.fullName,
    email: user.email,
    role: user.role,
    status: user.status,
    createdAt: user.createdAt,
  };
};

// ========================================
// 2. ĐĂNG NHẬP TÀI KHOẢN
// ========================================

export const loginUser = async (input: LoginInput) => {
  // Bước 1: Tìm tài khoản theo email
  const user = await User.findOne({
    email: input.email,
  }).select("+passwordHash");

  if (!user) {
    throw new InvalidCredentialsError();
  }

  // Bước 2: Kiểm tra mật khẩu
  const isPasswordValid = await compare(
    input.password,
    user.passwordHash
  );

  if (!isPasswordValid) {
    throw new InvalidCredentialsError();
  }

  // Bước 3: Kiểm tra tài khoản có bị khóa không
  if (user.status === "suspended") {
    throw new SuspendedAccountError();
  }

  // Bước 4: Tạo JWT với tokenVersion
  const accessToken = createAccessToken(
    String(user._id),
    user.tokenVersion ?? 0
  );

  // Bước 5: Trả kết quả đăng nhập
  return {
    accessToken,
    tokenType: "Bearer",
    expiresIn: 3600,
    user: {
      id: String(user._id),
      fullName: user.fullName,
      email: user.email,
      role: user.role,
      status: user.status,
    },
  };
};


import { compare, hash } from "bcryptjs";
import { User } from "../models/user.model";
import { createAccessToken } from "../utils/token";

import type {
  UpdateProfileInput,
  ChangePasswordInput,
} from "../validators/account.validator";

// ==================================
// CÁC LỖI NGHIỆP VỤ
// ==================================

export class AccountUnavailableError extends Error {
  constructor() {
    super("Tài khoản không tồn tại hoặc không hoạt động");
  }
}

export class IncorrectCurrentPasswordError extends Error {
  constructor() {
    super("Mật khẩu hiện tại không chính xác");
  }
}

export class SamePasswordError extends Error {
  constructor() {
    super("Mật khẩu mới phải khác mật khẩu hiện tại");
  }
}

export class PasswordChangeConflictError extends Error {
  constructor() {
    super(
      "Mật khẩu vừa được thay đổi. Vui lòng đăng nhập lại."
    );
  }
}

// ==================================
// CẬP NHẬT THÔNG TIN TÀI KHOẢN
// ==================================

export const updateMyProfile = async (
  userId: string,
  input: UpdateProfileInput
) => {
  const user = await User.findOneAndUpdate(
    {
      _id: userId,
      status: "active",
    },
    {
      $set: {
        fullName: input.fullName,
      },
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!user) {
    throw new AccountUnavailableError();
  }

  return {
    id: String(user._id),
    fullName: user.fullName,
    email: user.email,
    role: user.role,
    status: user.status,
    updatedAt: user.updatedAt,
  };
};

// ==================================
// ĐỔI MẬT KHẨU
// ==================================

export const changeMyPassword = async (
  userId: string,
  input: ChangePasswordInput
) => {
  // 1. Lấy thông tin tài khoản và mật khẩu
  const user = await User.findById(userId).select(
    "+passwordHash"
  );

  if (!user || user.status !== "active") {
    throw new AccountUnavailableError();
  }

  // 2. Xác minh mật khẩu hiện tại
  const isCurrentPasswordValid = await compare(
    input.currentPassword,
    user.passwordHash
  );

  if (!isCurrentPasswordValid) {
    throw new IncorrectCurrentPasswordError();
  }

  // 3. Không cho sử dụng lại mật khẩu hiện tại
  const isSamePassword = await compare(
    input.newPassword,
    user.passwordHash
  );

  if (isSamePassword) {
    throw new SamePasswordError();
  }

  // 4. Băm mật khẩu mới
  const newPasswordHash = await hash(
    input.newPassword,
    12
  );

  // 5. Cập nhật mật khẩu và phiên bản token
  const updatedUser = await User.findOneAndUpdate(
    {
      _id: userId,
      passwordHash: user.passwordHash,
      status: "active",
    },
    {
      $set: {
        passwordHash: newPasswordHash,
      },
      $inc: {
        tokenVersion: 1,
      },
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!updatedUser) {
    throw new PasswordChangeConflictError();
  }

  // 6. Tạo JWT mới theo phiên bản mới
  const accessToken = createAccessToken(
    String(updatedUser._id),
    updatedUser.tokenVersion
  );

  return {
    accessToken,
    tokenType: "Bearer",
    expiresIn: 3600,
  };
};

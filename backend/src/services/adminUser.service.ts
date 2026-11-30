
import { User } from "../models/user.model";

import type {
  AdminUserQueryInput,
  UpdateUserStatusInput,
} from "../validators/adminUser.validator";

// ======================================
// LỖI NGHIỆP VỤ
// ======================================

export class AdminUserError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string
  ) {
    super(message);
    this.name = "AdminUserError";
  }
}

// ======================================
// KIỂU DỮ LIỆU NGƯỜI DÙNG
// ======================================

type UserSummary = {
  _id: unknown;
  fullName: string;
  email: string;
  role: string;
  status: string;
};

// Chỉ trả về thông tin quản lý.
// Không bao giờ trả về passwordHash.
const formatUser = (user: UserSummary) => ({
  id: String(user._id),
  fullName: user.fullName,
  email: user.email,
  role: user.role,
  status: user.status,
});

// ======================================
// HỖ TRỢ TÌM KIẾM
// ======================================

// Tránh ký tự regex từ người dùng làm thay
// đổi ý nghĩa biểu thức tìm kiếm.
const escapeRegex = (value: string): string => {
  return value.replace(
    /[.*+?^${}()|[\]\\]/g,
    "\\$&"
  );
};

// ======================================
// 1. DANH SÁCH NGƯỜI DÙNG
// ======================================

export const getAdminUsers = async (
  query: AdminUserQueryInput
) => {
  const { page, limit } = query;

  const keyword = query.keyword
    ? escapeRegex(query.keyword)
    : undefined;

  // Chỉ quản lý Candidate và Recruiter.
  // Không liệt kê tài khoản Admin trong API này.
  const filter = {
    role: query.role ?? {
      $in: ["candidate", "recruiter"] as const,
    },

    ...(query.status
      ? { status: query.status }
      : {}),

    ...(keyword
      ? {
          $or: [
            {
              fullName: {
                $regex: keyword,
                $options: "i",
              },
            },
            {
              email: {
                $regex: keyword,
                $options: "i",
              },
            },
          ],
        }
      : {}),
  };

  const [users, total] = await Promise.all([
    User.find(filter)
      .select("fullName email role status")
      .sort({ _id: -1 })
      .skip((page - 1) * limit)
      .limit(limit),

    User.countDocuments(filter),
  ]);

  return {
    users: users.map(formatUser),

    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    },
  };
};

// ======================================
// 2. CHI TIẾT TÀI KHOẢN
// ======================================

export const getAdminUserDetail = async (
  userId: string
) => {
  const user = await User.findOne({
    _id: userId,
    role: {
      $in: ["candidate", "recruiter"],
    },
  }).select("fullName email role status");

  if (!user) {
    throw new AdminUserError(
      404,
      "Không tìm thấy tài khoản"
    );
  }

  return formatUser(user);
};

// ======================================
// 3. KHÓA HOẶC MỞ KHÓA TÀI KHOẢN
// ======================================

export const updateAdminUserStatus = async (
  adminId: string,
  userId: string,
  input: UpdateUserStatusInput
) => {
  // Ngăn Admin tự khóa tài khoản của mình.
  if (adminId === userId) {
    throw new AdminUserError(
      403,
      "Admin không được tự khóa tài khoản"
    );
  }

  // Không cho phép chỉnh sửa các tài khoản Admin.
  const existingUser = await User.findOne({
    _id: userId,
    role: {
      $in: ["candidate", "recruiter"],
    },
  }).select("status role");

  if (!existingUser) {
    throw new AdminUserError(
      404,
      "Không tìm thấy tài khoản được phép quản lý"
    );
  }

  if (existingUser.status === input.status) {
    throw new AdminUserError(
      409,
      "Tài khoản đã ở trạng thái này"
    );
  }

  // Kiểm tra trạng thái cũ để tránh ghi đè
  // thao tác cập nhật đồng thời.
  const updatedUser = await User.findOneAndUpdate(
    {
      _id: userId,

      role: {
        $in: ["candidate", "recruiter"],
      },

      status: existingUser.status,
    },
    {
      $set: {
        status: input.status,
      },

      // Vô hiệu hóa JWT đã được cấp trước đó.
      $inc: {
        tokenVersion: 1,
      },
    },
    {
      returnDocument: "after",
      runValidators: true,
    }
  ).select("fullName email role status");

  if (!updatedUser) {
    throw new AdminUserError(
      409,
      "Trạng thái tài khoản vừa thay đổi. Vui lòng thử lại"
    );
  }

  return formatUser(updatedUser);
};

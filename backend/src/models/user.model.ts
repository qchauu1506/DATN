
import { Schema, model } from "mongoose";

// Các vai trò trong hệ thống
export const USER_ROLES = [
  "admin",
  "recruiter",
  "candidate",
] as const;

export type UserRole = (typeof USER_ROLES)[number];

// Trạng thái tài khoản
export const USER_STATUSES = [
  "active",
  "suspended",
] as const;

export type UserStatus =
  (typeof USER_STATUSES)[number];

// Kiểu dữ liệu người dùng
export interface IUser {
  fullName: string;
  email: string;
  passwordHash: string;
  role: UserRole;
  status: UserStatus;
  tokenVersion: number;
  createdAt?: Date;
  updatedAt?: Date;
}

// Định nghĩa MongoDB Schema
const userSchema = new Schema<IUser>(
  {
    fullName: {
      type: String,
      required: [true, "Vui lòng nhập họ tên"],
      trim: true,
      minlength: 2,
      maxlength: 100,
    },

    email: {
      type: String,
      required: [true, "Vui lòng nhập email"],
      trim: true,
      lowercase: false,
      unique: true,
      match: [
        /^[^\s@]+@[^\s@]+\.[^\s@]+$/,
        "Email không hợp lệ",
      ],
    },

    passwordHash: {
      type: String,
      required: true,
      select: false,
    },

    role: {
      type: String,
      enum: USER_ROLES,
      required: true,
    },

    status: {
      type: String,
      enum: USER_STATUSES,
      default: "active",
    },
    tokenVersion: {
  type: Number,
  default: 0,
  min: 0,
},
  },
  {
    timestamps: true,
  }
);

// Tạo và xuất model
export const User = model<IUser>("User", userSchema);

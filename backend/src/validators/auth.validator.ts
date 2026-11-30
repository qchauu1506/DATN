
import { z } from "zod";

// Kiểm tra dữ liệu đăng ký
export const registerSchema = z.strictObject({
  fullName: z
    .string()
    .trim()
    .min(2, "Họ tên phải có ít nhất 2 ký tự")
    .max(100, "Họ tên không được quá 100 ký tự"),

  email: z
    .string()
    .trim()
    .toLowerCase()
    .pipe(z.email("Email không hợp lệ")),

  password: z
    .string()
    .min(8, "Mật khẩu phải có ít nhất 8 ký tự")
    .refine(
      (value) => Buffer.byteLength(value, "utf8") <= 72,
      "Mật khẩu không được vượt quá 72 byte"
    ),

  role: z.enum(["candidate", "recruiter"]),
});

export type RegisterInput = z.infer<
  typeof registerSchema
>;

// Kiểm tra dữ liệu đăng nhập
export const loginSchema = z.strictObject({
  email: z
    .string()
    .trim()
    .toLowerCase()
    .pipe(z.email("Email không hợp lệ")),

  password: z
    .string()
    .min(1, "Vui lòng nhập mật khẩu"),
});

export type LoginInput = z.infer<
  typeof loginSchema
>;

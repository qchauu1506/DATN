
import { z } from "zod";

// Kiểm tra dữ liệu cập nhật họ tên
export const updateProfileSchema = z.strictObject({
  fullName: z
    .string()
    .trim()
    .min(2, "Họ tên phải có ít nhất 2 ký tự")
    .max(100, "Họ tên không được quá 100 ký tự"),
});

// Kiểm tra dữ liệu đổi mật khẩu
export const changePasswordSchema = z
  .strictObject({
    currentPassword: z
      .string()
      .min(1, "Vui lòng nhập mật khẩu hiện tại"),

    newPassword: z
      .string()
      .min(8, "Mật khẩu mới phải có ít nhất 8 ký tự")
      .refine(
        (value) =>
          Buffer.byteLength(value, "utf8") <= 72,
        "Mật khẩu không được vượt quá 72 byte"
      ),
  })
  .refine(
    (data) =>
      data.currentPassword !== data.newPassword,
    {
      path: ["newPassword"],
      message:
        "Mật khẩu mới phải khác mật khẩu hiện tại",
    }
  );

export type UpdateProfileInput = z.infer<
  typeof updateProfileSchema
>;

export type ChangePasswordInput = z.infer<
  typeof changePasswordSchema
>;

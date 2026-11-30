
import { z } from "zod";

// ======================================
// TÌM KIẾM DANH SÁCH NGƯỜI DÙNG
// ======================================

export const adminUserQuerySchema = z.strictObject({
  page: z.coerce
    .number()
    .int()
    .min(1)
    .default(1),

  limit: z.coerce
    .number()
    .int()
    .min(1)
    .max(50)
    .default(10),

  role: z
    .enum(["candidate", "recruiter"])
    .optional(),

  status: z
    .enum(["active", "suspended"])
    .optional(),

  keyword: z
    .string()
    .trim()
    .min(1)
    .max(100)
    .optional(),
});

// ======================================
// KHÓA HOẶC MỞ KHÓA TÀI KHOẢN
// ======================================

export const updateUserStatusSchema = z.strictObject({
  status: z.enum(["active", "suspended"]),
});

// ======================================
// TYPESCRIPT TYPES
// ======================================

export type AdminUserQueryInput = z.infer<
  typeof adminUserQuerySchema
>;

export type UpdateUserStatusInput = z.infer<
  typeof updateUserStatusSchema
>;


import { z } from "zod";

// Dữ liệu tải CV lên
export const createCVSchema = z.strictObject({
  title: z
    .string()
    .trim()
    .min(3, "Tên CV phải có ít nhất 3 ký tự")
    .max(100, "Tên CV không được quá 100 ký tự"),
});

// Dữ liệu đổi tên CV
export const updateCVSchema = z.strictObject({
  title: z
    .string()
    .trim()
    .min(3, "Tên CV phải có ít nhất 3 ký tự")
    .max(100, "Tên CV không được quá 100 ký tự"),
});

export type CreateCVInput = z.infer<
  typeof createCVSchema
>;

export type UpdateCVInput = z.infer<
  typeof updateCVSchema
>;

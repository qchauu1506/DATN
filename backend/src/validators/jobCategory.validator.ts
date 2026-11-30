
import { z } from "zod";

// Kiểm tra khi tạo danh mục
export const createCategorySchema = z.strictObject({
  name: z
    .string()
    .trim()
    .min(2, "Tên danh mục phải có ít nhất 2 ký tự")
    .max(100, "Tên danh mục không được quá 100 ký tự"),
});

// Kiểm tra khi cập nhật danh mục
export const updateCategorySchema = z
  .strictObject({
    name: z
      .string()
      .trim()
      .min(2, "Tên danh mục phải có ít nhất 2 ký tự")
      .max(100, "Tên danh mục quá dài")
      .optional(),

    isActive: z.boolean().optional(),
  })
  .refine(
    (data) => Object.keys(data).length > 0,
    "Cần có ít nhất một trường để cập nhật"
  );

import { z } from "zod";
import { COMPANY_SIZES } from "../models/company.model";

// Kiểm tra URL, chỉ chấp nhận HTTP/HTTPS
const webUrlSchema = z.url({
  protocol: /^https?$/,
});

// ================================================
// BỔ SUNG: URL KHÔNG BẮT BUỘC
// Cho phép:
// - Không truyền dữ liệu
// - Chuỗi rỗng
// - URL HTTP/HTTPS hợp lệ
// ================================================

const optionalWebUrlSchema = z
  .string()
  .trim()
  .pipe(
    z.union([
      z.literal(""),
      webUrlSchema,
    ])
  )
  .optional();

// ================================================
// DỮ LIỆU TẠO CÔNG TY
// ================================================

export const createCompanySchema = z.strictObject({
  name: z
    .string()
    .trim()
    .min(2, "Tên công ty phải có ít nhất 2 ký tự")
    .max(150, "Tên công ty quá dài"),

  industry: z
    .string()
    .trim()
    .min(2, "Vui lòng nhập lĩnh vực")
    .max(100, "Lĩnh vực quá dài"),

  companySize: z.enum(COMPANY_SIZES),

  address: z
    .string()
    .trim()
    .min(5, "Vui lòng nhập địa chỉ đầy đủ")
    .max(300, "Địa chỉ quá dài"),

  description: z
    .string()
    .trim()
    .max(5000, "Giới thiệu quá dài")
    .optional(),

  // Website được phép để trống.
  website: optionalWebUrlSchema,

  // Giữ lại logoUrl để tương thích dữ liệu cũ.
  // Logo mới được tải trực tiếp từ thiết bị
  // thông qua CompanyMedia.
  logoUrl: optionalWebUrlSchema,
});

// ================================================
// DỮ LIỆU CẬP NHẬT CÔNG TY
// ================================================

export const updateCompanySchema =
  createCompanySchema
    .partial()
    .refine(
      (data) => Object.keys(data).length > 0,
      "Cần cung cấp ít nhất một trường để cập nhật"
    );

// ================================================
// KIỂU DỮ LIỆU
// ================================================

export type CreateCompanyInput = z.infer<
  typeof createCompanySchema
>;

export type UpdateCompanyInput = z.infer<
  typeof updateCompanySchema
>;
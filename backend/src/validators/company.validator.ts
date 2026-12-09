import { z } from "zod";
import { COMPANY_SIZES } from "../models/company.model";

const webUrlSchema = z.url({ protocol: /^https?$/ });
const optionalWebUrlSchema = z.string().trim()
  .pipe(z.union([z.literal(""), webUrlSchema])).optional();

// Bỏ trống hoặc không gửi đều hợp lệ; chuỗi rỗng cho phép xóa thông tin cũ.
const optionalEmail = z.string().trim().max(254)
  .pipe(z.union([z.literal(""), z.email()])).optional();
const optionalPhone = z.string().trim().max(30).refine((value) => {
  if (value === "") return true;
  const digits = value.replace(/[^0-9]/g, "");
  return /^\+?[0-9 ().-]+$/.test(value) && digits.length >= 7 && digits.length <= 15;
}, "Số điện thoại không hợp lệ").optional();

export const createCompanySchema = z.strictObject({
  name: z.string().trim().min(2, "Tên công ty phải có ít nhất 2 ký tự").max(150, "Tên công ty quá dài"),
  industry: z.string().trim().min(2, "Vui lòng nhập lĩnh vực").max(100, "Lĩnh vực quá dài"),
  companySize: z.enum(COMPANY_SIZES),
  address: z.string().trim().min(5, "Vui lòng nhập địa chỉ đầy đủ").max(300, "Địa chỉ quá dài"),
  description: z.string().trim().max(5000, "Giới thiệu quá dài").optional(),
  website: optionalWebUrlSchema,
  logoUrl: optionalWebUrlSchema,
  taxCode: z.string().trim().max(30, "Mã số thuế quá dài").optional(),
  email: optionalEmail,
  phone: optionalPhone,
  city: z.string().trim().max(150, "Tên tỉnh/thành phố quá dài").optional(),
});

export const updateCompanySchema = createCompanySchema.partial().refine(
  (data) => Object.keys(data).length > 0,
  "Cần cung cấp ít nhất một trường để cập nhật"
);

export type CreateCompanyInput = z.infer<typeof createCompanySchema>;
export type UpdateCompanyInput = z.infer<typeof updateCompanySchema>;

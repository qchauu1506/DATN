import { z } from "zod";

// ======================================
// KIỂM TRA MONGODB OBJECT ID
// ======================================

// MongoDB ObjectId gồm 24 ký tự hex
const objectIdSchema = z.string().regex(
  /^[a-fA-F0-9]{24}$/,
  "ID không hợp lệ"
);

// ======================================
// KIỂM TRA THÔNG TIN LIÊN HỆ
// ======================================

const contactSnapshotSchema = z.strictObject({
  // Họ và tên ứng viên
  fullName: z
    .string()
    .trim()
    .min(2, "Họ và tên quá ngắn")
    .max(120, "Họ và tên không quá 120 ký tự"),

  // Email liên hệ
  email: z
    .string()
    .trim()
    .toLowerCase()
    .max(254, "Email không quá 254 ký tự")
    .pipe(z.email("Email liên hệ không hợp lệ")),

  // Số điện thoại liên hệ
  phone: z
    .string()
    .trim()
    .max(20, "Số điện thoại không quá 20 ký tự")
    .regex(
      /^\+?[0-9][0-9\s-]{7,18}$/,
      "Số điện thoại không hợp lệ"
    ),

  // Địa điểm làm việc mong muốn
  targetLocation: z
    .string()
    .trim()
    .max(200, "Địa điểm không quá 200 ký tự")
    .optional(),
});

// ======================================
// KIỂM TRA DỮ LIỆU GỬI ĐƠN ỨNG TUYỂN
// ======================================

export const createApplicationSchema = z.strictObject({
  // ID tin tuyển dụng
  jobId: objectIdSchema,

  // ID CV được lựa chọn
  cvId: objectIdSchema,

  // Thông tin liên hệ tại thời điểm ứng tuyển
  contactSnapshot: contactSnapshotSchema.optional(),

  // Thư giới thiệu
  coverLetter: z
    .string()
    .trim()
    .max(
      3000,
      "Lời giới thiệu không được quá 3000 ký tự"
    )
    .optional(),
});

// ======================================
// PHÂN TRANG LỊCH SỬ ỨNG TUYỂN
// ======================================

export const applicationPaginationSchema =
  z.strictObject({
    page: z.coerce
      .number()
      .int()
      .min(1)
      .default(1),

    limit: z.coerce
      .number()
      .int()
      .min(1)
      .max(30)
      .default(10),
  });

// ======================================
// EXPORT TYPE
// ======================================

export type CreateApplicationInput = z.infer<
  typeof createApplicationSchema
>;

export type ApplicationPaginationInput = z.infer<
  typeof applicationPaginationSchema
>;
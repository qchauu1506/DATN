import { z } from "zod";

// Định dạng tháng: YYYY-MM
const monthSchema = z
  .string()
  .regex(
    /^\d{4}-(0[1-9]|1[0-2])$/,
    "Ngày phải có dạng YYYY-MM"
  );

// ===================================
// KIỂM TRA HỌC VẤN
// ===================================

const educationSchema = z
  .strictObject({
    school: z.string().trim().min(2).max(200),

    degree: z.string().trim().min(2).max(100),

    major: z.string().trim().max(150).optional(),

    startDate: monthSchema,

    endDate: monthSchema.optional(),
  })
  .refine(
    (data) =>
      !data.endDate ||
      data.endDate >= data.startDate,
    {
      path: ["endDate"],
      message:
        "Thời gian kết thúc phải sau hoặc bằng thời gian bắt đầu",
    }
  );

// ===================================
// KIỂM TRA KINH NGHIỆM
// ===================================

const experienceSchema = z
  .strictObject({
    company: z.string().trim().min(2).max(200),

    position: z.string().trim().min(2).max(150),

    startDate: monthSchema,

    endDate: monthSchema.optional(),

    description: z
      .string()
      .trim()
      .max(2000)
      .optional(),
  })
  .refine(
    (data) =>
      !data.endDate ||
      data.endDate >= data.startDate,
    {
      path: ["endDate"],
      message:
        "Thời gian kết thúc không hợp lệ",
    }
  );

// ===================================
// KIỂM TRA HỒ SƠ ỨNG VIÊN
// ===================================

export const createCandidateProfileSchema =
  z.strictObject({

    // Họ và tên ứng viên
    fullName: z
      .string()
      .trim()
      .min(2, "Họ và tên quá ngắn")
      .max(120, "Họ và tên không quá 120 ký tự")
      .optional(),

    // Email liên hệ
    contactEmail: z
      .email("Email liên hệ không hợp lệ")
      .max(254)
      .transform((email) =>
        email.trim().toLowerCase()
      )
      .optional(),

    // Vị trí công việc mong muốn
    headline: z
      .string()
      .trim()
      .min(5, "Vị trí mong muốn quá ngắn")
      .max(150),

    // Số điện thoại
    phone: z
      .string()
      .trim()
      .regex(
        /^\+?[0-9][0-9\s-]{7,18}$/,
        "Số điện thoại không hợp lệ"
      )
      .optional(),

    // Khu vực - giữ lại để tương thích code cũ
    location: z
      .string()
      .trim()
      .min(2, "Vui lòng nhập khu vực")
      .max(200),

    // Nơi ở hiện tại
    currentLocation: z
      .string()
      .trim()
      .min(2, "Khu vực hiện tại quá ngắn")
      .max(200, "Khu vực không quá 200 ký tự")
      .optional(),

    // Danh sách nơi làm việc mong muốn
    preferredLocations: z
      .array(
        z
          .string()
          .trim()
          .min(2)
          .max(200)
      )
      .max(
        10,
        "Chỉ được chọn tối đa 10 khu vực"
      )
      .optional(),

    // Sẵn sàng chuyển nơi ở để làm việc
    willingToRelocate: z
      .boolean()
      .optional(),

    // Giới thiệu bản thân
    about: z
      .string()
      .trim()
      .max(3000)
      .optional(),

    // Danh sách kỹ năng
    skills: z
      .array(
        z.string().trim().min(1).max(50)
      )
      .max(30)
      .optional(),

    // Học vấn
    education: z
      .array(educationSchema)
      .max(20)
      .optional(),

    // Kinh nghiệm làm việc
    experience: z
      .array(experienceSchema)
      .max(30)
      .optional(),

    // Đường dẫn Portfolio
    portfolioUrl: z
      .url({ protocol: /^https?$/ })
      .optional(),
  });

// ===================================
// CẬP NHẬT HỒ SƠ ỨNG VIÊN
// ===================================

// Chỉ cần gửi các trường muốn sửa
export const updateCandidateProfileSchema =
  createCandidateProfileSchema
    .partial()
    .refine(
      (data) => Object.keys(data).length > 0,
      "Cần cung cấp ít nhất một trường"
    );

// ===================================
// EXPORT TYPE
// ===================================

export type CreateCandidateProfileInput =
  z.infer<typeof createCandidateProfileSchema>;

export type UpdateCandidateProfileInput =
  z.infer<typeof updateCandidateProfileSchema>;
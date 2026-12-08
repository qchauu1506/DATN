import { z } from "zod";
import { isValidObjectId } from "mongoose";

import {
  WORKPLACE_TYPES,
  EMPLOYMENT_TYPES,
  EXPERIENCE_LEVELS,
} from "../models/job.model";

// ======================================
// OBJECT ID
// ======================================

const objectIdSchema = z
  .string()
  .refine(isValidObjectId, "ID không hợp lệ");

// ======================================
// MỨC LƯƠNG KHI TẠO VÀ CHỈNH SỬA TIN
// ======================================

const optionalSalarySchema = z.preprocess(
  (value) => {
    if (value === "") return null;

    if (
      typeof value === "string" &&
      /^\d+$/.test(value.trim())
    ) {
      return Number(value.trim());
    }

    return value;
  },
  z.number()
    .int()
    .nonnegative()
    .nullable()
    .optional()
);

// ======================================
// SỐ LƯỢNG TUYỂN DỤNG
// ======================================

const optionalHiringCountSchema = z.preprocess(
  (value) => {
    if (
      typeof value === "string" &&
      /^\d+$/.test(value.trim())
    ) {
      return Number(value.trim());
    }

    return value;
  },
  z.number().int().min(1).max(1000).optional()
);

// ======================================
// HẠN ỨNG TUYỂN
// ======================================

const deadlineSchema = z.preprocess(
  (value) => {
    if (typeof value !== "string") return value;

    const text = value.trim();

    // Ngày từ DatePicker:
    // quy ước cuối ngày tại Việt Nam.
    if (/^\d{4}-\d{2}-\d{2}$/.test(text)) {
      return `${text}T23:59:59+07:00`;
    }

    // DateTime local chưa có timezone.
    if (
      /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?$/
        .test(text)
    ) {
      return `${text}+07:00`;
    }

    return text;
  },
  z.iso.datetime({ offset: true })
);

// ======================================
// DỮ LIỆU TIN TUYỂN DỤNG
// ======================================

const jobFieldsSchema = z.strictObject({
  title: z.string().trim().min(5).max(150),

  categoryId: objectIdSchema,

  description: z.string().trim().min(20).max(10000),

  requirements: z.string().trim().min(10).max(5000),

  benefits: z.string().trim().max(5000).optional(),

  location: z.string().trim().min(2).max(200),

  workplaceType: z.enum(WORKPLACE_TYPES),

  employmentType: z.enum(EMPLOYMENT_TYPES),

  experienceLevel: z.enum(EXPERIENCE_LEVELS),

  salaryMin: optionalSalarySchema,

  salaryMax: optionalSalarySchema,

  salaryNegotiable: z.boolean().optional(),

  hiringCount: optionalHiringCountSchema,

  applicationDeadline: deadlineSchema,
});

// ======================================
// TẠO TIN
// ======================================

export const createJobSchema =
  jobFieldsSchema.superRefine((data, ctx) => {
    if (
      data.salaryMin != null &&
      data.salaryMax != null &&
      data.salaryMin > data.salaryMax
    ) {
      ctx.addIssue({
        code: "custom",
        path: ["salaryMax"],
        message:
          "Lương tối đa phải lớn hơn hoặc bằng lương tối thiểu",
      });
    }
  });

// ======================================
// CẬP NHẬT TIN
// ======================================

export const updateJobSchema = jobFieldsSchema
  .partial()
  .refine(
    (data) => Object.keys(data).length > 0,
    "Cần cung cấp ít nhất một trường để cập nhật"
  );

// ======================================
// PHÂN TRANG
// Giữ limit tối đa 50 như bản cũ.
// ======================================

export const paginationSchema = z.strictObject({
  page: z.coerce.number().int().min(1).default(1),

  limit: z.coerce
    .number()
    .int()
    .min(1)
    .max(50)
    .default(10),
});

// ======================================
// BỔ SUNG: MỨC LƯƠNG TÌM KIẾM
// ======================================

const searchSalarySchema = z.preprocess(
  (value) => {
    if (
      typeof value === "string" &&
      /^\d+$/.test(value.trim())
    ) {
      return Number(value.trim());
    }

    return value;
  },

  z.number()
    .int()
    .nonnegative()
    .max(Number.MAX_SAFE_INTEGER)
    .optional()
);

// ======================================
// BỔ SUNG: KIỂU SẮP XẾP
// ======================================

export const JOB_SORT_TYPES = [
  "newest",
  "salary_desc",
  "salary_asc",
  "deadline",
] as const;

// ======================================
// BỔ SUNG: LOẠI LƯƠNG
// ======================================

export const JOB_SALARY_TYPES = [
  "all",
  "disclosed",
  "negotiable",
] as const;

// ======================================
// TÌM KIẾM VIỆC LÀM
// Giữ bộ lọc cũ và bổ sung bộ lọc lương.
// ======================================

export const searchJobsSchema = paginationSchema
  .extend({
    keyword: z.string().trim().max(100).optional(),

    location: z.string().trim().max(100).optional(),

    categoryId: objectIdSchema.optional(),

    workplaceType: z.enum(WORKPLACE_TYPES).optional(),

    employmentType: z.enum(EMPLOYMENT_TYPES).optional(),

    // Bộ lọc lương mới.
    minSalary: searchSalarySchema,

    maxSalary: searchSalarySchema,

    salaryType: z.enum(JOB_SALARY_TYPES).default("all"),

    includeNegotiable: z
      .enum(["true", "false"])
      .default("false")
      .transform((value) => value === "true"),

    sort: z.enum(JOB_SORT_TYPES).default("newest"),
  })
  .superRefine((data, ctx) => {
    if (
      data.minSalary !== undefined &&
      data.maxSalary !== undefined &&
      data.minSalary > data.maxSalary
    ) {
      ctx.addIssue({
        code: "custom",
        path: ["maxSalary"],
        message:
          "Mức lương tối đa phải lớn hơn hoặc bằng mức tối thiểu",
      });
    }

    if (
      data.salaryType === "negotiable" &&
      (
        data.minSalary !== undefined ||
        data.maxSalary !== undefined
      )
    ) {
      ctx.addIssue({
        code: "custom",
        path: ["salaryType"],
        message:
          "Không thể lọc khoảng lương khi chỉ chọn lương thỏa thuận",
      });
    }
  });

// ======================================
// TYPES
// ======================================

export type CreateJobInput = z.infer<
  typeof createJobSchema
>;

export type UpdateJobInput = z.infer<
  typeof updateJobSchema
>;

export type PaginationInput = z.infer<
  typeof paginationSchema
>;

export type SearchJobsInput = z.infer<
  typeof searchJobsSchema
>;
import { z } from "zod";
import { isValidObjectId } from "mongoose";

import {
  WORKPLACE_TYPES,
  EMPLOYMENT_TYPES,
  EXPERIENCE_LEVELS,
} from "../models/job.model";

// Giữ nguyên ObjectId và enum theo model hiện tại của Salio.
const objectIdSchema = z
  .string()
  .refine(isValidObjectId, "ID không hợp lệ");

// TextField của Flutter có thể gửi lương dưới dạng chuỗi "12000000".
// Chỉ chuyển đổi chuỗi số nguyên hợp lệ, không nhận giá trị giả định.
const optionalSalarySchema = z.preprocess((value) => {
  if (value === "") return null;
  if (typeof value === "string" && /^\d+$/.test(value.trim())) {
    return Number(value.trim());
  }
  return value;
}, z.number().int().nonnegative().nullable().optional());

const optionalHiringCountSchema = z.preprocess((value) => {
  if (typeof value === "string" && /^\d+$/.test(value.trim())) {
    return Number(value.trim());
  }
  return value;
}, z.number().int().min(1).max(1000).optional());

// Hỗ trợ cả ISO có offset/Z, ngày yyyy-MM-dd từ DatePicker,
// và Dart DateTime.toIso8601String() (local, không chứa offset).
// Với ngày không có múi giờ, quy ước Asia/Ho_Chi_Minh (+07:00).
const deadlineSchema = z.preprocess((value) => {
  if (typeof value !== "string") return value;
  const text = value.trim();
  if (/^\d{4}-\d{2}-\d{2}$/.test(text)) {
    return `${text}T23:59:59+07:00`;
  }
  if (/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?$/.test(text)) {
    return `${text}+07:00`;
  }
  return text;
}, z.iso.datetime({ offset: true }));

// Giữ strictObject: không cho phép chỉnh sửa tùy ý các trường như
// companyId, recruiterId, status, publishedAt từ request của Recruiter.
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

export const createJobSchema = jobFieldsSchema.superRefine((data, ctx) => {
  if (data.salaryMin != null && data.salaryMax != null &&
      data.salaryMin > data.salaryMax) {
    ctx.addIssue({
      code: "custom",
      path: ["salaryMax"],
      message: "Lương tối đa phải lớn hơn hoặc bằng lương tối thiểu",
    });
  }
});

export const updateJobSchema = jobFieldsSchema
  .partial()
  .refine(
    (data) => Object.keys(data).length > 0,
    "Cần cung cấp ít nhất một trường để cập nhật"
  );

// Tăng tối đa từ 30 lên 50 để hỗ trợ bảng Recruiter chọn 5/10/20/50 dòng.
export const paginationSchema = z.strictObject({
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(10),
});

export const searchJobsSchema = paginationSchema.extend({
  keyword: z.string().trim().max(100).optional(),
  location: z.string().trim().max(100).optional(),
  categoryId: objectIdSchema.optional(),
  workplaceType: z.enum(WORKPLACE_TYPES).optional(),
  employmentType: z.enum(EMPLOYMENT_TYPES).optional(),
});

export type CreateJobInput = z.infer<typeof createJobSchema>;
export type UpdateJobInput = z.infer<typeof updateJobSchema>;
export type PaginationInput = z.infer<typeof paginationSchema>;
export type SearchJobsInput = z.infer<typeof searchJobsSchema>;

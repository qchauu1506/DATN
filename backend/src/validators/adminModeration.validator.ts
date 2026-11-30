
import { z } from "zod";
import { JOB_STATUSES } from "../models/job.model";

const objectId = z.string().regex(
  /^[a-fA-F0-9]{24}$/,
  "ID MongoDB không hợp lệ"
);

const pagination = {
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(10),
};

// Lọc công ty
export const adminCompanyQuerySchema = z.strictObject({
  ...pagination,
  keyword: z.string().trim().max(100).optional(),
  status: z.enum(["active", "suspended"]).optional(),
});

// Khóa / mở công ty
export const companyModerationSchema = z
  .strictObject({
    status: z.enum(["active", "suspended"]),
    reason: z.string().trim().min(10).max(500).optional(),
  })
  .superRefine((data, ctx) => {
    if (data.status === "suspended" && !data.reason) {
      ctx.addIssue({
        code: "custom",
        path: ["reason"],
        message: "Cần nhập lý do khi khóa công ty",
      });
    }
  });

// Lọc tin tuyển dụng
export const adminJobQuerySchema = z.strictObject({
  ...pagination,
  keyword: z.string().trim().max(100).optional(),
  status: z.enum(JOB_STATUSES).optional(),
  companyId: objectId.optional(),
});

// Đóng tin
export const closeJobSchema = z.strictObject({
  reason: z.string().trim().min(10).max(500),
});

// Tạo danh mục
export const createAdminCategorySchema = z.strictObject({
  name: z.string().trim().min(2).max(100),
  slug: z
    .string()
    .trim()
    .min(2)
    .max(100)
    .regex(
      /^[a-z0-9]+(?:-[a-z0-9]+)*$/,
      "Slug chỉ được dùng chữ thường, số và dấu gạch ngang"
    ),
});

// Cập nhật danh mục
export const updateAdminCategorySchema =
  createAdminCategorySchema
    .partial()
    .safeExtend({
      isActive: z.boolean().optional(),
    })
    .refine(
      (data) => Object.keys(data).length > 0,
      "Cần cung cấp ít nhất một trường"
    );

export const adminCategoryQuerySchema = z.strictObject({
  isActive: z.enum(["true", "false"]).optional(),
});

export type AdminCompanyQuery = z.infer<
  typeof adminCompanyQuerySchema
>;

export type CompanyModerationInput = z.infer<
  typeof companyModerationSchema
>;

export type AdminJobQuery = z.infer<
  typeof adminJobQuerySchema
>;

export type CloseJobInput = z.infer<
  typeof closeJobSchema
>;

export type CreateAdminCategoryInput = z.infer<
  typeof createAdminCategorySchema
>;

export type UpdateAdminCategoryInput = z.infer<
  typeof updateAdminCategorySchema
>;

export type AdminCategoryQuery = z.infer<
  typeof adminCategoryQuerySchema
>;


import { z } from "zod";

import {
  REPORT_TARGET_TYPES,
  REPORT_REASONS,
  REPORT_STATUSES,
} from "../models/report.model";

// MongoDB ObjectId
const objectId = z.string().regex(
  /^[a-fA-F0-9]{24}$/,
  "ID không hợp lệ"
);

// ======================================
// GỬI BÁO CÁO
// ======================================

export const createReportSchema = z.strictObject({
  targetType: z.enum(REPORT_TARGET_TYPES),
  targetId: objectId,
  reason: z.enum(REPORT_REASONS),

  description: z
    .string()
    .trim()
    .min(15, "Mô tả cần ít nhất 15 ký tự")
    .max(1500),
});

// ======================================
// PHÂN TRANG
// ======================================

export const reportPaginationSchema = z.strictObject({
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int()
    .min(1).max(30).default(10),
});

// ======================================
// ADMIN LỌC DANH SÁCH
// ======================================

export const adminReportQuerySchema =
  reportPaginationSchema.extend({
    status: z.enum(REPORT_STATUSES).optional(),
    targetType: z.enum(REPORT_TARGET_TYPES).optional(),
  });

// ======================================
// ADMIN CẬP NHẬT TRẠNG THÁI
// ======================================

export const updateReportStatusSchema = z
  .strictObject({
    status: z.enum([
      "reviewing",
      "resolved",
      "dismissed",
    ]),

    adminNote: z
      .string()
      .trim()
      .max(1000)
      .optional(),
  })
  .superRefine((data, ctx) => {
    if (
      data.status !== "reviewing" &&
      (!data.adminNote ||
        data.adminNote.length < 10)
    ) {
      ctx.addIssue({
        code: "custom",
        path: ["adminNote"],
        message:
          "Khi kết thúc báo cáo, cần ghi chú ít nhất 10 ký tự",
      });
    }
  });

// ======================================
// TYPES
// ======================================

export type CreateReportInput = z.infer<
  typeof createReportSchema
>;

export type ReportPaginationInput = z.infer<
  typeof reportPaginationSchema
>;

export type AdminReportQueryInput = z.infer<
  typeof adminReportQuerySchema
>;

export type UpdateReportStatusInput = z.infer<
  typeof updateReportStatusSchema
>;

import { z } from "zod";

import {
  APPLICATION_STATUSES,
} from "../models/application.model";

const objectIdSchema = z.string().regex(
  /^[a-fA-F0-9]{24}$/,
  "ID không hợp lệ"
);

// Lọc danh sách ứng tuyển
export const recruiterApplicationQuerySchema =
  z.strictObject({
    page: z.coerce.number().int().min(1).default(1),

    limit: z.coerce.number().int()
      .min(1).max(30).default(10),

    jobId: objectIdSchema.optional(),

    status: z.enum(APPLICATION_STATUSES).optional(),
  });

// Recruiter không được tự đặt submitted hoặc withdrawn
export const updateApplicationStatusSchema =
  z.strictObject({
    status: z.enum([
      "reviewing",
      "shortlisted",
      "interviewing",
      "hired",
      "rejected",
    ]),
  });

export type RecruiterApplicationQuery = z.infer<
  typeof recruiterApplicationQuerySchema
>;

export type RecruiterStatusInput = z.infer<
  typeof updateApplicationStatusSchema
>;
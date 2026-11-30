
import { z } from "zod";

// Kiểm tra MongoDB ObjectId
const objectIdSchema = z.string().regex(
  /^[a-fA-F0-9]{24}$/,
  "ID không hợp lệ"
);

// ===================================
// THÔNG TIN LỊCH PHỎNG VẤN
// ===================================

const interviewFields = z
  .strictObject({
    scheduledAt: z.iso.datetime({
      offset: true,
    }),

    durationMinutes: z
      .number()
      .int()
      .min(15)
      .max(180),

    mode: z.enum(["online", "onsite"]),

    meetingUrl: z
      .url({ protocol: /^https$/ })
      .optional(),

    address: z
      .string()
      .trim()
      .min(5)
      .max(300)
      .optional(),

    note: z
      .string()
      .trim()
      .max(1000)
      .optional(),
  })
  .superRefine((data, ctx) => {
    // Phỏng vấn online phải có link họp
    if (data.mode === "online" && !data.meetingUrl) {
      ctx.addIssue({
        code: "custom",
        path: ["meetingUrl"],
        message: "Phỏng vấn online cần link họp HTTPS",
      });
    }

    // Phỏng vấn trực tiếp phải có địa điểm
    if (data.mode === "onsite" && !data.address) {
      ctx.addIssue({
        code: "custom",
        path: ["address"],
        message: "Phỏng vấn trực tiếp cần địa điểm",
      });
    }

    if (data.mode === "online" && data.address) {
      ctx.addIssue({
        code: "custom",
        path: ["address"],
        message: "Phỏng vấn online không cần địa điểm",
      });
    }

    if (data.mode === "onsite" && data.meetingUrl) {
      ctx.addIssue({
        code: "custom",
        path: ["meetingUrl"],
        message: "Phỏng vấn trực tiếp không cần link họp",
      });
    }
  });

// ===================================
// TẠO LỊCH PHỎNG VẤN
// ===================================

export const createInterviewSchema =
  interviewFields.safeExtend({
    applicationId: objectIdSchema,
  });

// ===================================
// ĐỔI LỊCH PHỎNG VẤN
// ===================================

export const rescheduleInterviewSchema =
  interviewFields;

// ===================================
// HOÀN TẤT PHỎNG VẤN
// ===================================

export const completeInterviewSchema = z.strictObject({
  decision: z.enum(["hired", "rejected"]),
});

// ===================================
// TYPESCRIPT TYPES
// ===================================

export type InterviewScheduleInput = z.infer<
  typeof rescheduleInterviewSchema
>;

export type CreateInterviewInput = z.infer<
  typeof createInterviewSchema
>;

export type CompleteInterviewInput = z.infer<
  typeof completeInterviewSchema
>;

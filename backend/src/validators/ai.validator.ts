
import { z } from "zod";

// ======================================
// 1. COMMON VALIDATORS
// ======================================

export const objectIdSchema = z
  .string()
  .trim()
  .regex(
    /^[a-fA-F0-9]{24}$/,
    "ID không hợp lệ"
  );

// Hỗ trợ JSON và multipart/form-data.
export const booleanInputSchema =
  z.union([
    z.boolean(),
    z.literal("true"),
    z.literal("false"),
  ]).transform(
    (value) =>
      value === true ||
      value === "true"
  );

// ======================================
// 2. CANDIDATE MATCHING
// ======================================

export const candidateMatchingSchema =
  z.object({
    jobId: objectIdSchema,

    cvId: objectIdSchema.optional(),

    consent: booleanInputSchema
      .optional()
      .default(false),
  }).strict();

// ======================================
// 3. RECRUITER MATCHING
// ======================================

export const recruiterMatchingSchema =
  z.object({
    applicationId: objectIdSchema,

    consent: booleanInputSchema
      .optional()
      .default(false),
  }).strict();

// ======================================
// 4. PAGINATION
// ======================================

export const aiPaginationSchema =
  z.object({
    page: z.coerce
      .number()
      .int()
      .min(1)
      .max(10000)
      .default(1),

    limit: z.coerce
      .number()
      .int()
      .min(1)
      .max(50)
      .default(20),
  }).strict();

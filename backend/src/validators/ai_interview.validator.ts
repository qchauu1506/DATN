
import { z } from "zod";

import {
  objectIdSchema,
  booleanInputSchema,
  aiPaginationSchema,
} from "./ai.validator";

// ======================================
// 1. CANDIDATE PRACTICE
// ======================================

export const startPracticeSchema =
  z.object({
    jobId: objectIdSchema,

    cvId: objectIdSchema.optional(),

    forceNew: booleanInputSchema
      .optional()
      .default(false),

    consent: booleanInputSchema
      .optional()
      .default(false),
  }).strict();

// ======================================
// 2. RECRUITER PREPARATION
// ======================================

export const startPreparationSchema =
  z.object({
    applicationId: objectIdSchema,

    forceNew: booleanInputSchema
      .optional()
      .default(false),

    consent: booleanInputSchema
      .optional()
      .default(false),
  }).strict();

// ======================================
// 3. ANSWER ITEM
// ======================================

const answerItemSchema = z.object({
  questionNo: z
    .number()
    .int()
    .min(1)
    .max(5),

  answer: z
    .string()
    .trim()
    .max(4000),
}).strict();

const hasUniqueQuestionNumbers = (
  items: Array<{
    questionNo: number;
  }>
): boolean => {
  return new Set(
    items.map(
      (item) => item.questionNo
    )
  ).size === items.length;
};

// ======================================
// 4. SAVE DRAFT
// ======================================

export const savePracticeAnswersSchema =
  z.object({
    answers: z
      .array(answerItemSchema)
      .min(1)
      .max(5)
      .refine(
        hasUniqueQuestionNumbers,
        "Câu trả lời bị trùng số thứ tự"
      ),
  }).strict();

// ======================================
// 5. SUBMIT PRACTICE
// ======================================

export const submitPracticeSchema =
  z.object({
    answers: z
      .array(answerItemSchema)
      .length(5)
      .refine(
        hasUniqueQuestionNumbers,
        "Câu trả lời bị trùng số thứ tự"
      ),

    consent: booleanInputSchema
      .optional()
      .default(false),
  }).strict();

// ======================================
// 6. PRACTICE HISTORY
// ======================================

export const practiceHistorySchema =
  aiPaginationSchema.extend({
    jobId: objectIdSchema.optional(),
  });

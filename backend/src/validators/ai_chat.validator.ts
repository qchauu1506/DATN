import { z } from "zod";

import {
  objectIdSchema,
  aiPaginationSchema,
} from "./ai.validator";

export const sendChatMessageSchema = z
  .object({
    chatId: objectIdSchema.optional(),

    message: z
      .string()
      .trim()
      .min(1, "Vui lòng nhập nội dung")
      .max(2000, "Tin nhắn quá dài"),
  })
  .strict();

export const chatHistorySchema =
  aiPaginationSchema;

export const chatIdSchema =
  objectIdSchema;

export const chatIntentSchema = z
  .object({
    intent: z.enum([
      "general",
      "search_jobs",
      "my_applications",
      "my_interviews",
      "my_jobs",
      "recruitment_statistics",
    ]),

    keyword: z.string().max(150),

    location: z.string().max(150),
  })
  .strict();

export const chatResponseSchema = z
  .object({
    reply: z
      .string()
      .trim()
      .min(1)
      .max(6000),
  })
  .strict();

export type SendChatMessageInput =
  z.infer<typeof sendChatMessageSchema>;

export type ChatIntent =
  z.infer<typeof chatIntentSchema>;
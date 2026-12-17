
import { Types } from "mongoose";

import {
  AIChat,
  type IAIChatMessage,
} from "../../models/ai-chat.model";

import {
  chatIntentSchema,
  chatResponseSchema,
  sendChatMessageSchema,
  type SendChatMessageInput,
} from "../../validators/ai_chat.validator";

import {
  CHAT_INTENT_PROMPT,
  CHAT_RESPONSE_PROMPT,
} from "./ai_chat.prompts";

import {
  executeChatTool,
  type ChatUserContext,
} from "./ai_chat_tools.service";

import {
  generateGeminiJSON,
} from "./gemini.service";

import { AIError } from "./ai_error";

// ======================================
// 1. CONFIGURATION
// ======================================

const MAX_CHAT_MESSAGES = 100;

const MAX_CHATS_PER_USER = 30;

const CONTEXT_MESSAGE_LIMIT = 12;

const CONTEXT_CHAR_LIMIT = 16000;

const CHAT_DISCLAIMER =
  "AI chỉ mang tính chất tham khảo " +
  "và không thể thay thế quyết định " +
  "của con người.";

const activeChatUsers =
  new Set<string>();

// ======================================
// 2. COMMON HELPERS
// ======================================

const requireObjectId = (
  value: string
): Types.ObjectId => {
  if (!/^[a-fA-F0-9]{24}$/.test(value)) {
    throw new AIError(
      400,
      "ID không hợp lệ"
    );
  }

  return new Types.ObjectId(value);
};

const requireChatUser = (
  user: ChatUserContext
): Types.ObjectId => {
  if (
    user.role !== "candidate" &&
    user.role !== "recruiter"
  ) {
    throw new AIError(
      403,
      "Bạn không có quyền sử dụng chatbot"
    );
  }

  return requireObjectId(user.userId);
};

const buildChatTitle = (
  message: string
): string => {
  const normalized = message
    .replace(/\s+/g, " ")
    .trim();

  const characters =
    Array.from(normalized);

  if (characters.length <= 45) {
    return normalized;
  }

  return (
    characters.slice(0, 45).join("") +
    "..."
  );
};

const buildChatContext = (
  messages: IAIChatMessage[]
) => {
  const recent = messages.slice(
    -CONTEXT_MESSAGE_LIMIT
  );

  const context: {
    role: "user" | "assistant";
    content: string;
  }[] = [];

  let remainingChars =
    CONTEXT_CHAR_LIMIT;

  for (
    let index = recent.length - 1;
    index >= 0;
    index--
  ) {
    const message = recent[index];

    if (!message) {
      continue;
    }

    if (
      message.content.length >
      remainingChars
    ) {
      break;
    }

    context.unshift({
      role: message.role,
      content: message.content,
    });

    remainingChars -=
      message.content.length;
  }

  // Không bắt đầu lịch sử bằng câu
  // trả lời thiếu câu hỏi tương ứng.
  if (
    context[0]?.role === "assistant"
  ) {
    context.shift();
  }

  return context;
};

// ======================================
// 3. SEND CHAT MESSAGE
// ======================================

export const sendChatMessage = async (
  user: ChatUserContext,
  input: SendChatMessageInput
) => {
  const userId =
    requireChatUser(user);

  const parsed =
    sendChatMessageSchema.safeParse(
      input
    );

  if (!parsed.success) {
    throw new AIError(
      400,
      parsed.error.issues[0]?.message ??
        "Tin nhắn không hợp lệ"
    );
  }

  const {
    chatId,
    message,
  } = parsed.data;

  const lockKey = String(userId);

  if (
    activeChatUsers.has(lockKey)
  ) {
    throw new AIError(
      409,
      "Trợ lý đang xử lý tin nhắn trước. " +
        "Vui lòng đợi trong giây lát."
    );
  }

  activeChatUsers.add(lockKey);

  try {
    // ----------------------------------
    // 3.1. LOAD EXISTING CHAT
    // ----------------------------------

    const chat = chatId
      ? await AIChat.findOne({
          _id: requireObjectId(chatId),
          userId,
        })
      : null;

    if (chatId && !chat) {
      throw new AIError(
        404,
        "Không tìm thấy cuộc trò chuyện"
      );
    }

    if (
      chat &&
      chat.messages.length + 2 >
        MAX_CHAT_MESSAGES
    ) {
      throw new AIError(
        409,
        "Cuộc trò chuyện đã đạt giới hạn. " +
          "Vui lòng tạo cuộc trò chuyện mới."
      );
    }

    // ----------------------------------
    // 3.2. CHECK STORAGE LIMIT
    // ----------------------------------

    if (!chat) {
      const totalChats =
        await AIChat.countDocuments({
          userId,
        });

      if (
        totalChats >=
        MAX_CHATS_PER_USER
      ) {
        throw new AIError(
          409,
          "Bạn đã đạt giới hạn " +
            "30 cuộc trò chuyện. " +
            "Vui lòng xóa cuộc trò chuyện cũ."
        );
      }
    }

    // ----------------------------------
    // 3.3. BUILD CONVERSATION CONTEXT
    // ----------------------------------

    const history =
      buildChatContext(
        chat?.messages ?? []
      );

    // ----------------------------------
    // 3.4. ANALYZE USER INTENT
    // ----------------------------------

    const intentResult =
      await generateGeminiJSON(
        CHAT_INTENT_PROMPT,

        {
          role: user.role,
          history,
          message,
        },

        chatIntentSchema,

        {
          temperature: 0,
          maxOutputTokens: 2048,
        }
      );

    const intent =
      intentResult.data;

    // ----------------------------------
    // 3.5. EXECUTE AUTHORIZED TOOL
    // ----------------------------------

    let systemData: unknown;

    try {
      systemData =
        await executeChatTool(
          user,
          intent
        );
    } catch (error) {
      // Yêu cầu không phù hợp với vai trò.
      // Không truy xuất dữ liệu trái quyền.
      if (
        error instanceof AIError &&
        error.statusCode === 403
      ) {
        systemData = {
          type: "access_denied",
          reason:
            "Requested information is " +
            "not available for this role.",
        };
      } else {
        throw error;
      }
    }

    // ----------------------------------
    // 3.6. GENERATE CHAT RESPONSE
    // ----------------------------------

    const responseResult =
      await generateGeminiJSON(
        CHAT_RESPONSE_PROMPT,

        {
          role: user.role,

          currentTime:
            new Date().toISOString(),

          timeZone:
            "Asia/Ho_Chi_Minh",

          history,

          message,

          intent: intent.intent,

          systemData,
        },

        chatResponseSchema,

        {
          temperature: 0.3,
          maxOutputTokens: 4096,
        }
      );

    const reply =
      responseResult.data.reply.trim();

    // ----------------------------------
    // 3.7. PREPARE MESSAGES
    // ----------------------------------

    const userMessage: IAIChatMessage = {
      role: "user",

      content: message,

      createdAt: new Date(),
    };

    const assistantMessage:
      IAIChatMessage = {
        role: "assistant",

        content: reply,

        createdAt: new Date(),
      };

    const newMessages = [
      userMessage,
      assistantMessage,
    ];

    // ----------------------------------
    // 3.8. SAVE CONVERSATION
    // ----------------------------------

    let savedChat;

    if (chat) {
      // Cập nhật nguyên tử, kiểm tra lại
      // quyền sở hữu và phiên bản dữ liệu.
      savedChat =
        await AIChat.findOneAndUpdate(
          {
            _id: chat._id,

            userId,

            updatedAt: chat.updatedAt,

            $expr: {
              $lte: [
                {
                  $size: "$messages",
                },
                MAX_CHAT_MESSAGES - 2,
              ],
            },
          },

          {
            $push: {
              messages: {
                $each: newMessages,
              },
            },
          },

          {
            new: true,
            runValidators: true,
          }
        );

      if (!savedChat) {
        throw new AIError(
          409,
          "Cuộc trò chuyện đã thay đổi. " +
            "Vui lòng tải lại và thử lại."
        );
      }
    } else {
      savedChat = await AIChat.create({
        userId,

        title: buildChatTitle(message),

        messages: newMessages,
      });
    }

    // ----------------------------------
    // 3.9. RETURN RESULT
    // ----------------------------------

    return {
      success: true,

      data: {
        chatId:
          String(savedChat._id),

        title: savedChat.title,

        message: assistantMessage,

        messageCount:
          savedChat.messages.length,

        createdAt:
          savedChat.createdAt,

        updatedAt:
          savedChat.updatedAt,

        // Dữ liệu tra cứu chỉ trả về
        // cho request hiện tại.
        // Không lưu bản sao vào MongoDB.
        context: systemData,

        disclaimer: CHAT_DISCLAIMER,
      },
    };
  } finally {
    activeChatUsers.delete(lockKey);
  }
};

// ======================================
// 4. GET CHAT HISTORY
// ======================================

export const getChatHistory = async (
  user: ChatUserContext,
  page = 1,
  limit = 20
) => {
  const userId =
    requireChatUser(user);

  const safePage =
    Number.isInteger(page)
      ? Math.min(
          Math.max(page, 1),
          10000
        )
      : 1;

  const safeLimit =
    Number.isInteger(limit)
      ? Math.min(
          Math.max(limit, 1),
          50
        )
      : 20;

  const skip =
    (safePage - 1) * safeLimit;

  const [chats, total] =
    await Promise.all([
      AIChat.find({
        userId,
      })
        .select(
          "_id title createdAt updatedAt"
        )
        .sort({
          updatedAt: -1,
          _id: -1,
        })
        .skip(skip)
        .limit(safeLimit)
        .lean(),

      AIChat.countDocuments({
        userId,
      }),
    ]);

  return {
    success: true,

    data: chats.map((chat) => ({
      chatId: String(chat._id),

      title: chat.title,

      createdAt: chat.createdAt,

      updatedAt: chat.updatedAt,
    })),

    pagination: {
      page: safePage,

      limit: safeLimit,

      total,

      totalPages:
        Math.ceil(total / safeLimit),
    },
  };
};

// ======================================
// 5. GET CHAT DETAIL
// ======================================

export const getChatDetail = async (
  user: ChatUserContext,
  chatId: string
) => {
  const userId =
    requireChatUser(user);

  const chat = await AIChat.findOne({
    _id: requireObjectId(chatId),
    userId,
  }).lean();

  if (!chat) {
    throw new AIError(
      404,
      "Không tìm thấy cuộc trò chuyện"
    );
  }

  return {
    success: true,

    data: {
      chatId: String(chat._id),

      title: chat.title,

      messages: chat.messages.map(
        (message) => ({
          role: message.role,

          content: message.content,

          createdAt: message.createdAt,
        })
      ),

      messageCount:
        chat.messages.length,

      createdAt: chat.createdAt,

      updatedAt: chat.updatedAt,

      disclaimer: CHAT_DISCLAIMER,
    },
  };
};

// ======================================
// 6. DELETE CHAT
// ======================================

export const deleteChat = async (
  user: ChatUserContext,
  chatId: string
) => {
  const userId =
    requireChatUser(user);

  const objectId =
    requireObjectId(chatId);

  if (
    activeChatUsers.has(String(userId))
  ) {
    throw new AIError(
      409,
      "Trợ lý đang xử lý tin nhắn. " +
        "Vui lòng thử lại sau."
    );
  }

  const deleted =
    await AIChat.findOneAndDelete({
      _id: objectId,
      userId,
    });

  if (!deleted) {
    throw new AIError(
      404,
      "Không tìm thấy cuộc trò chuyện"
    );
  }

  return {
    success: true,

    message:
      "Đã xóa cuộc trò chuyện",
  };
};

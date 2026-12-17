import { Schema, model, Types } from "mongoose";

export interface IAIChatMessage {
  role: "user" | "assistant";
  content: string;
  createdAt: Date;
}

export interface IAIChat {
  userId: Types.ObjectId;
  title: string;
  messages: IAIChatMessage[];
  createdAt?: Date;
  updatedAt?: Date;
}

const messageSchema = new Schema<IAIChatMessage>(
  {
    role: {
      type: String,
      enum: ["user", "assistant"],
      required: true,
    },

    content: {
      type: String,
      required: true,
      trim: true,
      maxlength: 6000,
    },

    createdAt: {
      type: Date,
      default: Date.now,
      required: true,
    },
  },
  {
    _id: false,
  }
);

const aiChatSchema = new Schema<IAIChat>(
  {
    userId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      immutable: true,
    },

    title: {
      type: String,
      required: true,
      trim: true,
      maxlength: 100,
    },

    messages: {
      type: [messageSchema],
      default: [],
      validate: {
        validator: (messages: IAIChatMessage[]) =>
          messages.length <= 100,

        message:
          "Cuộc trò chuyện đã đạt giới hạn tin nhắn",
      },
    },
  },
  {
    timestamps: true,
    collection: "ai_chats",
  }
);

aiChatSchema.index({
  userId: 1,
  updatedAt: -1,
});

export const AIChat = model<IAIChat>(
  "AIChat",
  aiChatSchema
);
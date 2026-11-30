
import { Schema, model, Types } from "mongoose";

export interface IUserAvatar {
  userId: Types.ObjectId;
  data: Buffer;
  contentType: string;
  createdAt?: Date;
  updatedAt?: Date;
}

const userAvatarSchema = new Schema<IUserAvatar>(
  {
    userId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      unique: true,
    },

    data: {
      type: Buffer,
      required: true,
      select: false,
    },

    contentType: {
      type: String,
      enum: ["image/jpeg"],
      default: "image/jpeg",
      required: true,
    },
  },
  {
    timestamps: true,
  }
);

export const UserAvatar = model<IUserAvatar>(
  "UserAvatar",
  userAvatarSchema
);

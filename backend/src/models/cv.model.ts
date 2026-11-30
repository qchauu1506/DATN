
import { Schema, model, Types } from "mongoose";

// Cấu trúc bản ghi CV
export interface ICV {
  userId: Types.ObjectId;
  title: string;

  // ID file PDF được lưu trong GridFS
  fileId: Types.ObjectId;

  originalFileName: string;
  fileSize: number;
  mimeType: string;

  createdAt?: Date;
  updatedAt?: Date;
}

// MongoDB Schema
const cvSchema = new Schema<ICV>(
  {
    userId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      immutable: true,
      index: true,
    },

    title: {
      type: String,
      required: true,
      trim: true,
      minlength: 3,
      maxlength: 100,
    },

    fileId: {
      type: Schema.Types.ObjectId,
      required: true,
      unique: true,
      immutable: true,
    },

    originalFileName: {
      type: String,
      required: true,
      maxlength: 160,
    },

    fileSize: {
      type: Number,
      required: true,
      min: 1,
    },

    mimeType: {
      type: String,
      enum: ["application/pdf"],
      default: "application/pdf",
    },
  },
  {
    timestamps: true,
  }
);

// Tối ưu truy vấn danh sách CV theo ứng viên
cvSchema.index({
  userId: 1,
  createdAt: -1,
});

export const CV = model<ICV>("CV", cvSchema);

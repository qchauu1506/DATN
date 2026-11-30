import { Schema, model, type InferSchemaType } from "mongoose";

/**
 * Hồ sơ gỡ tin do Admin thực hiện.
 * Lưu riêng để KHÔNG cần sửa Job schema đang sử dụng trong Salio.
 * Dữ liệu gốc Job, JobApplication, Interview, Report vẫn được giữ làm bằng chứng.
 */
const adminRemovedJobSchema = new Schema(
  {
    jobId: {
      type: Schema.Types.ObjectId,
      ref: "Job",
      required: true,
      unique: true,
      index: true,
    },
    adminId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
    },
    reason: { type: String, required: true, trim: true, maxlength: 500 },
    previousStatus: {
      type: String,
      enum: ["draft", "published", "closed"],
      required: true,
    },
  },
  { timestamps: true, versionKey: false }
);

export type IAdminRemovedJob = InferSchemaType<typeof adminRemovedJobSchema>;
export const AdminRemovedJob = model<IAdminRemovedJob>(
  "AdminRemovedJob",
  adminRemovedJobSchema
);

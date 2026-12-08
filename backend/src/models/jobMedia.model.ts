import { Schema, model, type Types } from "mongoose";

export interface IJobMedia {
  jobId: Types.ObjectId;
  coverData: Buffer;
  coverContentType: string;
}

const schema = new Schema<IJobMedia>({
  jobId: { type: Schema.Types.ObjectId, ref: "Job", required: true, unique: true },
  coverData: { type: Buffer, required: true, select: false },
  coverContentType: { type: String, required: true, enum: ["image/jpeg", "image/png", "image/webp"] },
}, { timestamps: true, collection: "job_media" });

export const JobMedia = model<IJobMedia>("JobMedia", schema);

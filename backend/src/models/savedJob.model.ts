import { Schema, model, type Types } from "mongoose";

export interface ISavedJob {
  candidateId: Types.ObjectId;
  jobId: Types.ObjectId;
  titleSnapshot: string;
  createdAt?: Date;
  updatedAt?: Date;
}

const schema = new Schema<ISavedJob>({
  candidateId: { type: Schema.Types.ObjectId, ref: "User", required: true, immutable: true },
  jobId: { type: Schema.Types.ObjectId, ref: "Job", required: true, immutable: true },
  titleSnapshot: { type: String, required: true, trim: true },
}, { timestamps: true, collection: "saved_jobs" });
schema.index({ candidateId: 1, jobId: 1 }, { unique: true });
schema.index({ candidateId: 1, createdAt: -1, _id: -1 });
export const SavedJob = model<ISavedJob>("SavedJob", schema);

import { Schema, model, Types } from "mongoose";

export interface ICompanyReview {
  companyId: Types.ObjectId;
  candidateId: Types.ObjectId;
  rating: number;
  comment: string;
  status: "visible" | "hidden";
  moderationReason: string;
  moderatedBy: Types.ObjectId | null;
  moderatedAt: Date | null;
  createdAt?: Date;
  updatedAt?: Date;
}

const schema = new Schema<ICompanyReview>({
  companyId: { type: Schema.Types.ObjectId, ref: "Company", required: true, immutable: true },
  candidateId: { type: Schema.Types.ObjectId, ref: "User", required: true, immutable: true },
  rating: { type: Number, required: true, min: 1, max: 5, validate: Number.isInteger },
  comment: { type: String, trim: true, maxlength: 1500, default: "" },
  status: { type: String, enum: ["visible", "hidden"], default: "visible", required: true },
  moderationReason: { type: String, default: "", maxlength: 1000 },
  moderatedBy: { type: Schema.Types.ObjectId, ref: "User", default: null },
  moderatedAt: { type: Date, default: null },
}, { timestamps: true, collection: "company_reviews" });

schema.index({ companyId: 1, candidateId: 1 }, { unique: true });
schema.index({ companyId: 1, status: 1, createdAt: -1, _id: -1 });

export const CompanyReview = model<ICompanyReview>("CompanyReview", schema);

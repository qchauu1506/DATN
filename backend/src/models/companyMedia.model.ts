import { Schema, model, type Types } from "mongoose";

export interface ICompanyMedia {
  companyId: Types.ObjectId;
  logoData?: Buffer;
  logoContentType?: string;
  coverData?: Buffer;
  coverContentType?: string;
  createdAt?: Date;
  updatedAt?: Date;
}

const schema = new Schema<ICompanyMedia>({
  companyId: { type: Schema.Types.ObjectId, ref: "Company", required: true, unique: true },
  logoData: { type: Buffer, select: false },
  logoContentType: { type: String, default: "" },
  coverData: { type: Buffer, select: false },
  coverContentType: { type: String, default: "" },
}, { timestamps: true, collection: "company_media" });

export const CompanyMedia = model<ICompanyMedia>("CompanyMedia", schema);

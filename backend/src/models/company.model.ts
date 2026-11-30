import {
  Schema,
  model,
  Types,
} from "mongoose";

// Các quy mô doanh nghiệp
export const COMPANY_SIZES = [
  "1-10",
  "11-50",
  "51-200",
  "201-500",
  "501+",
] as const;

export type CompanySize =
  (typeof COMPANY_SIZES)[number];

// Kiểu dữ liệu công ty
export interface ICompany {
  recruiterId: Types.ObjectId;
  name: string;
  industry: string;
  companySize: CompanySize;
  address: string;
  description?: string;
  website?: string;
  logoUrl?: string;
  createdAt?: Date;
  updatedAt?: Date;
  status?: "active" | "suspended";
moderationReason?: string;
moderatedAt?: Date | null;
moderatedBy?: Types.ObjectId | null;
}

// MongoDB Schema
const companySchema = new Schema<ICompany>(
  {
    recruiterId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      unique: true,
    },

    name: {
      type: String,
      required: true,
      trim: true,
      minlength: 2,
      maxlength: 150,
    },

    industry: {
      type: String,
      required: true,
      trim: true,
      maxlength: 100,
    },

    companySize: {
      type: String,
      enum: COMPANY_SIZES,
      required: true,
    },

    address: {
      type: String,
      required: true,
      trim: true,
      maxlength: 300,
    },

    description: {
      type: String,
      trim: true,
      maxlength: 5000,
    },

    website: {
      type: String,
      trim: true,
    },

    logoUrl: {
      type: String,
      trim: true,
    },
    status: {
  type: String,
  enum: ["active", "suspended"],
  default: "active",
  required: true,
},

moderationReason: {
  type: String,
  trim: true,
  default: "",
  maxlength: 500,
},

moderatedAt: {
  type: Date,
  default: null,
},

moderatedBy: {
  type: Schema.Types.ObjectId,
  ref: "User",
  default: null,
},
  },
  {
    timestamps: true,
  }
);

export const Company = model<ICompany>(
  "Company",
  companySchema
);
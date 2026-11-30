
import { Schema, model } from "mongoose";

// Kiểu dữ liệu danh mục
export interface IJobCategory {
  name: string;
  slug: string;
  isActive: boolean;
  createdAt?: Date;
  updatedAt?: Date;
}

// MongoDB Schema
const jobCategorySchema = new Schema<IJobCategory>(
  {
    name: {
      type: String,
      required: true,
      trim: true,
      minlength: 2,
      maxlength: 100,
    },

    slug: {
      type: String,
      required: true,
      unique: true,
      lowercase: true,
      trim: true,
      match: /^[a-z0-9]+(?:-[a-z0-9]+)*$/,
    },

    isActive: {
      type: Boolean,
      default: true,
    },
  },
  {
    timestamps: true,
  }
);

export const JobCategory = model<IJobCategory>(
  "JobCategory",
  jobCategorySchema
);

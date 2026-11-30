
import { Schema, model, Types } from "mongoose";

// Hình thức làm việc
export const WORKPLACE_TYPES = [
  "onsite",
  "hybrid",
  "remote",
] as const;

// Loại hình công việc
export const EMPLOYMENT_TYPES = [
  "full_time",
  "part_time",
  "internship",
  "contract",
] as const;

// Mức kinh nghiệm
export const EXPERIENCE_LEVELS = [
  "intern",
  "fresher",
  "junior",
  "mid",
  "senior",
] as const;

// Trạng thái tin tuyển dụng
export const JOB_STATUSES = [
  "draft",
  "published",
  "closed",
] as const;

export type WorkplaceType =
  (typeof WORKPLACE_TYPES)[number];

export type EmploymentType =
  (typeof EMPLOYMENT_TYPES)[number];

export type ExperienceLevel =
  (typeof EXPERIENCE_LEVELS)[number];

export type JobStatus =
  (typeof JOB_STATUSES)[number];

// Cấu trúc dữ liệu
export interface IJob {
  recruiterId: Types.ObjectId;
  companyId: Types.ObjectId;
  categoryId: Types.ObjectId;

  title: string;
  description: string;
  requirements: string;
  benefits: string;

  location: string;
  workplaceType: WorkplaceType;
  employmentType: EmploymentType;
  experienceLevel: ExperienceLevel;

  salaryMin: number | null;
  salaryMax: number | null;
  salaryNegotiable: boolean;

  hiringCount: number;
  applicationDeadline: Date;

  status: JobStatus;
  publishedAt: Date | null;

  createdAt?: Date;
  updatedAt?: Date;
  closedByAdminReason?: string;
closedByAdminAt?: Date | null;
closedByAdminId?: Types.ObjectId | null;
}

const jobSchema = new Schema<IJob>(
  {
    recruiterId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      immutable: true,
    },

    companyId: {
      type: Schema.Types.ObjectId,
      ref: "Company",
      required: true,
      immutable: true,
    },

    categoryId: {
      type: Schema.Types.ObjectId,
      ref: "JobCategory",
      required: true,
    },

    title: {
      type: String,
      required: true,
      trim: true,
      minlength: 5,
      maxlength: 150,
    },

    description: {
      type: String,
      required: true,
      trim: true,
      minlength: 20,
      maxlength: 10000,
    },

    requirements: {
      type: String,
      required: true,
      trim: true,
      minlength: 10,
      maxlength: 5000,
    },

    benefits: {
      type: String,
      trim: true,
      maxlength: 5000,
      default: "",
    },

    location: {
      type: String,
      required: true,
      trim: true,
      maxlength: 200,
    },

    workplaceType: {
      type: String,
      enum: WORKPLACE_TYPES,
      required: true,
    },

    employmentType: {
      type: String,
      enum: EMPLOYMENT_TYPES,
      required: true,
    },

    experienceLevel: {
      type: String,
      enum: EXPERIENCE_LEVELS,
      required: true,
    },

    salaryMin: {
      type: Number,
      min: 0,
      default: null,
    },

    salaryMax: {
      type: Number,
      min: 0,
      default: null,
    },

    salaryNegotiable: {
      type: Boolean,
      default: false,
    },

    hiringCount: {
      type: Number,
      required: true,
      min: 1,
      max: 1000,
      default: 1,
    },

    applicationDeadline: {
      type: Date,
      required: true,
    },

    status: {
      type: String,
      enum: JOB_STATUSES,
      default: "draft",
    },

    publishedAt: {
      type: Date,
      default: null,
    },
    closedByAdminReason: {
  type: String,
  trim: true,
  default: "",
  maxlength: 500,
},

closedByAdminAt: {
  type: Date,
  default: null,
},

closedByAdminId: {
  type: Schema.Types.ObjectId,
  ref: "User",
  default: null,
},
  },
  {
    timestamps: true,
  }
);

// Chỉ mục phục vụ quản lý và tìm kiếm
jobSchema.index({
  recruiterId: 1,
  createdAt: -1,
});

jobSchema.index({
  status: 1,
  applicationDeadline: 1,
  publishedAt: -1,
});

jobSchema.index({
  categoryId: 1,
  status: 1,
});

export const Job = model<IJob>("Job", jobSchema);

import { Schema, model, Types } from "mongoose";

// ======================================
// CÁC GIÁ TRỊ ĐƯỢC CHO PHÉP
// ======================================

export const REPORT_TARGET_TYPES = [
  "job",
  "company",
  "candidate",
  "company_review",
] as const;

export const REPORT_REASONS = [
  "spam",
  "fraud",
  "misleading",
  "inappropriate",
  "other",
] as const;

export const REPORT_STATUSES = [
  "pending",
  "reviewing",
  "resolved",
  "dismissed",
] as const;

export type ReportTargetType =
  (typeof REPORT_TARGET_TYPES)[number];

export type ReportReason =
  (typeof REPORT_REASONS)[number];

export type ReportStatus =
  (typeof REPORT_STATUSES)[number];

// ======================================
// REPORT INTERFACE
// ======================================

export interface IReport {
  reporterId: Types.ObjectId;

  targetType: ReportTargetType;
  targetId: Types.ObjectId;

  // Bản chụp nhận xét tại thời điểm gửi báo cáo (chỉ Admin xem).
  reviewSnapshot?: {
    companyId: Types.ObjectId;
    rating: number;
    comment: string;
    updatedAt: Date;
  };

  reason: ReportReason;
  description: string;

  status: ReportStatus;
  adminNote: string;

  handledBy: Types.ObjectId | null;
  handledAt: Date | null;

  createdAt?: Date;
  updatedAt?: Date;
}

// ======================================
// MONGOOSE SCHEMA
// ======================================
const reviewSnapshotSchema = new Schema({
  companyId: { type: Schema.Types.ObjectId, required: true },
  rating: { type: Number, required: true, min: 1, max: 5 },
  comment: { type: String, default: "", maxlength: 1500 },
  updatedAt: { type: Date, required: true },
}, { _id: false });

const reportSchema = new Schema<IReport>(
  {
    reporterId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      immutable: true,
    },

    targetType: {
      type: String,
      enum: REPORT_TARGET_TYPES,
      required: true,
      immutable: true,
    },

    targetId: {
      type: Schema.Types.ObjectId,
      required: true,
      immutable: true,
    },

    reviewSnapshot: { type: reviewSnapshotSchema, default: undefined, immutable: true },

    reason: {
      type: String,
      enum: REPORT_REASONS,
      required: true,
      immutable: true,
    },

    description: {
      type: String,
      required: true,
      trim: true,
      minlength: 15,
      maxlength: 1500,
      immutable: true,
    },

    status: {
      type: String,
      enum: REPORT_STATUSES,
      default: "pending",
      required: true,
    },

    adminNote: {
      type: String,
      trim: true,
      default: "",
      maxlength: 1000,
    },

    handledBy: {
      type: Schema.Types.ObjectId,
      ref: "User",
      default: null,
    },

    handledAt: {
      type: Date,
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

// Một tài khoản chỉ gửi một báo cáo cho cùng một đối tượng (tin, công ty, ứng viên hoặc đánh giá).
reportSchema.index(
  {
    reporterId: 1,
    targetType: 1,
    targetId: 1,
  },
  { unique: true }
);

// Tối ưu danh sách Admin
reportSchema.index({
  status: 1,
  createdAt: -1,
});

// Tối ưu lịch sử báo cáo của người dùng
reportSchema.index({
  reporterId: 1,
  createdAt: -1,
});

export const Report = model<IReport>(
  "Report",
  reportSchema
);

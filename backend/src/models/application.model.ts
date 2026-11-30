import { Schema, model, Types } from "mongoose";

// Trạng thái đơn ứng tuyển
export const APPLICATION_STATUSES = [
  "submitted",
  "reviewing",
  "shortlisted",
  "interviewing",
  "hired",
  "rejected",
  "withdrawn",
] as const;

export type ApplicationStatus =
  (typeof APPLICATION_STATUSES)[number];

// Lịch sử thay đổi trạng thái
export interface IApplicationHistory {
  status: ApplicationStatus;
  changedBy: Types.ObjectId;
  actorRole: "candidate" | "recruiter" | "admin";
  changedAt: Date;
}

const historySchema = new Schema<IApplicationHistory>(
  {
    status: {
      type: String,
      enum: APPLICATION_STATUSES,
      required: true,
    },

    changedBy: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
    },

    actorRole: {
      type: String,
      enum: ["candidate", "recruiter", "admin"],
      required: true,
    },

    changedAt: {
      type: Date,
      required: true,
      default: Date.now,
    },
  },
  { _id: false }
);

// Hình thức phỏng vấn
export type InterviewMode = "online" | "onsite";

// Trạng thái phỏng vấn
export type InterviewStatus =
  "scheduled" | "completed" | "cancelled";

// Thông tin phỏng vấn
export interface IInterview {
  scheduledAt: Date;
  durationMinutes: number;
  mode: InterviewMode;

  meetingUrl: string;
  address: string;
  note: string;

  status: InterviewStatus;
  result?: "hired" | "rejected";
  completedAt?: Date | null;

  createdAt: Date;
  updatedAt: Date;
}

const interviewSchema = new Schema<IInterview>(
  {
    scheduledAt: {
      type: Date,
      required: true,
    },

    durationMinutes: {
      type: Number,
      required: true,
      min: 15,
      max: 180,
    },

    mode: {
      type: String,
      enum: ["online", "onsite"],
      required: true,
    },

    meetingUrl: {
      type: String,
      default: "",
    },

    address: {
      type: String,
      default: "",
      maxlength: 300,
    },

    note: {
      type: String,
      default: "",
      maxlength: 1000,
    },

    status: {
      type: String,
      enum: ["scheduled", "completed", "cancelled"],
      required: true,
    },

    result: {
      type: String,
      enum: ["hired", "rejected"],
      default: undefined,
    },

    completedAt: {
      type: Date,
      default: null,
    },

    createdAt: {
      type: Date,
      required: true,
    },

    updatedAt: {
      type: Date,
      required: true,
    },
  },
  { _id: false }
);

// Đơn ứng tuyển
export interface IApplication {
  candidateId: Types.ObjectId;
  jobId: Types.ObjectId;
  companyId: Types.ObjectId;

  // CV ban đầu được ứng viên lựa chọn
  cvId: Types.ObjectId;

  // Bản sao CV đã nộp, lưu độc lập trong GridFS
  cvSnapshotFileId: Types.ObjectId;
  cvTitleSnapshot: string;
  cvFileNameSnapshot: string;
  cvSizeSnapshot: number;

  // Lưu tên tại thời điểm ứng tuyển
  jobTitleSnapshot: string;
  companyNameSnapshot: string;

  // Lưu thông tin liên hệ tại thời điểm ứng tuyển
  contactSnapshot?: {
    fullName?: string;
    email?: string;
    phone?: string;
    targetLocation?: string;
  };

  // Thư giới thiệu
  coverLetter: string;

  // Trạng thái và lịch sử ứng tuyển
  status: ApplicationStatus;
  statusUpdatedAt: Date;
  statusHistory: IApplicationHistory[];

  // Thông tin phỏng vấn
  interview?: IInterview;

  createdAt?: Date;
  updatedAt?: Date;
}

// Schema đơn ứng tuyển
const applicationSchema = new Schema<IApplication>(
  {
    candidateId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      immutable: true,
    },

    jobId: {
      type: Schema.Types.ObjectId,
      ref: "Job",
      required: true,
      immutable: true,
    },

    companyId: {
      type: Schema.Types.ObjectId,
      ref: "Company",
      required: true,
      immutable: true,
    },

    // CV gốc
    cvId: {
      type: Schema.Types.ObjectId,
      ref: "CV",
      required: true,
      immutable: true,
    },

    // Bản sao CV trong GridFS
    cvSnapshotFileId: {
      type: Schema.Types.ObjectId,
      required: true,
      immutable: true,
      unique: true,
    },

    cvTitleSnapshot: {
      type: String,
      required: true,
      maxlength: 100,
      immutable: true,
    },

    cvFileNameSnapshot: {
      type: String,
      required: true,
      maxlength: 160,
      immutable: true,
    },

    cvSizeSnapshot: {
      type: Number,
      required: true,
      min: 1,
      immutable: true,
    },

    // Tên công việc tại thời điểm ứng tuyển
    jobTitleSnapshot: {
      type: String,
      required: true,
      immutable: true,
    },

    // Tên công ty tại thời điểm ứng tuyển
    companyNameSnapshot: {
      type: String,
      required: true,
      immutable: true,
    },

    // Thông tin liên hệ tại thời điểm ứng tuyển
    contactSnapshot: {
      fullName: {
        type: String,
        trim: true,
        maxlength: 120,
        immutable: true,
      },

      email: {
        type: String,
        trim: true,
        lowercase: true,
        maxlength: 254,
        immutable: true,
      },

      phone: {
        type: String,
        trim: true,
        maxlength: 20,
        immutable: true,
      },

      targetLocation: {
        type: String,
        trim: true,
        maxlength: 200,
        immutable: true,
      },
    },

    // Thư giới thiệu
    coverLetter: {
      type: String,
      trim: true,
      maxlength: 3000,
      default: "",
      immutable: true,
    },

    // Trạng thái đơn ứng tuyển
    status: {
      type: String,
      enum: APPLICATION_STATUSES,
      default: "submitted",
      required: true,
    },

    // Thời điểm cập nhật trạng thái
    statusUpdatedAt: {
      type: Date,
      default: Date.now,
      required: true,
    },

    // Lịch sử thay đổi trạng thái
    statusHistory: {
      type: [historySchema],
      default: [],
    },

    // Lịch phỏng vấn
    interview: {
      type: interviewSchema,
      default: undefined,
    },
  },
  {
    timestamps: true,
  }
);

// Mỗi ứng viên chỉ ứng tuyển một lần cho mỗi tin

applicationSchema.index(
  {
    candidateId: 1,
    jobId: 1,
  },
  {
    name: "uniq_active_candidate_job",
    unique: true,
    partialFilterExpression: {
      status: {
        $in: [
          "submitted",
          "reviewing",
          "shortlisted",
          "interviewing",
          "hired",
        ],
      },
    },
  }
);


// Lịch sử ứng tuyển của Candidate
applicationSchema.index({
  candidateId: 1,
  createdAt: -1,
});

// Phục vụ Recruiter quản lý ứng viên
applicationSchema.index({
  jobId: 1,
  createdAt: -1,
});

// Quản lý đơn ứng tuyển theo công ty và trạng thái
applicationSchema.index({
  companyId: 1,
  status: 1,
});

// Export model
export const JobApplication = model<IApplication>(
  "JobApplication",
  applicationSchema
);
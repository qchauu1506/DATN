
import { Schema, model, Types } from "mongoose";

export interface IAIMatchingResult {
  score: number;
  matchedCriteria: string[];
  experienceAnalysis: string;
  strengths: string[];
  missingSkills: string[];
  recommendations: string[];
}

export interface IAIMatching {
  userId: Types.ObjectId;
  role: "candidate" | "recruiter";

  jobId: Types.ObjectId;
  jobTitle: string;

  cvId?: Types.ObjectId;
  applicationId?: Types.ObjectId;

  cvName: string;
  cvSource: "saved" | "uploaded" | "application";

  cvHash: string;
  jdHash: string;

  result: IAIMatchingResult;

  model: string;
  promptVersion: string;

  createdAt?: Date;
  updatedAt?: Date;
}

const matchingResultSchema = new Schema<IAIMatchingResult>(
  {
    score: {
      type: Number,
      required: true,
      min: 0,
      max: 100,
    },

    matchedCriteria: {
      type: [String],
      default: [],
    },

    experienceAnalysis: {
      type: String,
      required: true,
      trim: true,
    },

    strengths: {
      type: [String],
      default: [],
    },

    missingSkills: {
      type: [String],
      default: [],
    },

    recommendations: {
      type: [String],
      default: [],
    },
  },
  { _id: false }
);

const aiMatchingSchema = new Schema<IAIMatching>(
  {
    userId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      immutable: true,
    },

    role: {
      type: String,
      enum: ["candidate", "recruiter"],
      required: true,
      immutable: true,
    },

    jobId: {
      type: Schema.Types.ObjectId,
      ref: "Job",
      required: true,
      immutable: true,
    },

    jobTitle: {
      type: String,
      required: true,
      trim: true,
      maxlength: 150,
    },

    cvId: {
      type: Schema.Types.ObjectId,
      ref: "CV",
      default: undefined,
    },

    applicationId: {
      type: Schema.Types.ObjectId,
      ref: "JobApplication",
      default: undefined,
      required: function (this: IAIMatching) {
        return this.role === "recruiter";
      },
    },

    cvName: {
      type: String,
      required: true,
      trim: true,
      maxlength: 255,
    },

    cvSource: {
      type: String,
      enum: ["saved", "uploaded", "application"],
      required: true,
    },

    cvHash: {
      type: String,
      required: true,
      match: /^[a-f0-9]{64}$/,
      immutable: true,
    },

    jdHash: {
      type: String,
      required: true,
      match: /^[a-f0-9]{64}$/,
      immutable: true,
    },

    result: {
      type: matchingResultSchema,
      required: true,
    },

    model: {
      type: String,
      required: true,
    },

    promptVersion: {
      type: String,
      required: true,
    },
  },
  {
    timestamps: true,
    collection: "ai_matchings",
  }
);

// Chống lưu kết quả trùng lặp của ứng viên
aiMatchingSchema.index(
  {
    userId: 1,
    jobId: 1,
    cvHash: 1,
    jdHash: 1,
    promptVersion: 1,
  },
  {
    unique: true,
    partialFilterExpression: {
      role: "candidate",
    },
  }
);

// Chống lưu kết quả trùng lặp của nhà tuyển dụng
aiMatchingSchema.index(
  {
    userId: 1,
    applicationId: 1,
    cvHash: 1,
    jdHash: 1,
    promptVersion: 1,
  },
  {
    unique: true,
    partialFilterExpression: {
      role: "recruiter",
    },
  }
);

// Truy vấn lịch sử theo công việc
aiMatchingSchema.index({
  userId: 1,
  role: 1,
  jobId: 1,
  createdAt: -1,
});

export const AIMatching = model<IAIMatching>(
  "AIMatching",
  aiMatchingSchema
);

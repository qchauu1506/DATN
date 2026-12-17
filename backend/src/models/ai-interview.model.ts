
import { Schema, model, Types } from "mongoose";

export type AIInterviewType =
  | "practice"
  | "preparation";

export type AIInterviewStatus =
  | "in_progress"
  | "evaluating"
  | "completed";

export interface IAIInterviewEvaluation {
  score: number;
  feedback: string;
  strengths: string[];
  improvements: string[];
  suggestedAnswer: string;
}

export interface IAIInterviewQuestion {
  questionNo: number;
  question: string;
  focus: string;
  expectedPoints: string[];

  // Dành cho nhà tuyển dụng
  suggestedAnswer?: string;

  // Dành cho ứng viên
  answer?: string;
  evaluation?: IAIInterviewEvaluation;
}

export interface IAIInterview {
  userId: Types.ObjectId;
  type: AIInterviewType;

  jobId: Types.ObjectId;
  jobTitle: string;

  cvId?: Types.ObjectId;
  applicationId?: Types.ObjectId;

  cvName?: string;

  cvSource:
    | "saved"
    | "uploaded"
    | "application"
    | "none";

  cvHash?: string;
  jdHash: string;

  questions: IAIInterviewQuestion[];

  overallScore?: number;
  overallFeedback?: string;

  status: AIInterviewStatus;

  model: string;
  evaluationModel?: string;
  promptVersion: string;

  evaluationStartedAt?: Date;
  completedAt?: Date;

  createdAt?: Date;
  updatedAt?: Date;
}

const evaluationSchema =
  new Schema<IAIInterviewEvaluation>(
    {
      score: {
        type: Number,
        required: true,
        min: 0,
        max: 100,
      },

      feedback: {
        type: String,
        required: true,
        trim: true,
      },

      strengths: {
        type: [String],
        default: [],
      },

      improvements: {
        type: [String],
        default: [],
      },

      suggestedAnswer: {
        type: String,
        required: true,
        trim: true,
      },
    },
    { _id: false }
  );

const questionSchema =
  new Schema<IAIInterviewQuestion>(
    {
      questionNo: {
        type: Number,
        required: true,
        min: 1,
        max: 5,
        validate: Number.isInteger,
      },

      question: {
        type: String,
        required: true,
        trim: true,
      },

      focus: {
        type: String,
        required: true,
        trim: true,
      },

      expectedPoints: {
        type: [String],
        required: true,
        validate: {
          validator: (values: string[]) =>
            values.length > 0 &&
            values.every(
              (value) => value.trim().length > 0
            ),
          message: "Thiếu tiêu chí đánh giá câu hỏi",
        },
      },

      suggestedAnswer: {
        type: String,
        default: undefined,
      },

      answer: {
        type: String,
        trim: true,
        maxlength: 10000,
        default: undefined,
      },

      evaluation: {
        type: evaluationSchema,
        default: undefined,
      },
    },
    { _id: false }
  );

const aiInterviewSchema = new Schema<IAIInterview>(
  {
    userId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      immutable: true,
    },

    type: {
      type: String,
      enum: ["practice", "preparation"],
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
      required: function (this: IAIInterview) {
        return this.type === "preparation";
      },
    },

    cvName: {
      type: String,
      trim: true,
      maxlength: 255,
      default: undefined,
    },

    cvSource: {
      type: String,
      enum: [
        "saved",
        "uploaded",
        "application",
        "none",
      ],
      required: true,
    },

    cvHash: {
      type: String,
      match: /^[a-f0-9]{64}$/,
      default: undefined,
      immutable: true,
    },

    jdHash: {
      type: String,
      required: true,
      match: /^[a-f0-9]{64}$/,
      immutable: true,
    },

    questions: {
      type: [questionSchema],
      required: true,

      validate: {
        validator: (
          questions: IAIInterviewQuestion[]
        ) => {
          if (questions.length !== 5) {
            return false;
          }

          const numbers = questions.map(
            (item) => item.questionNo
          );

          const texts = questions.map((item) =>
            item.question
              .normalize("NFC")
              .trim()
              .replace(/\s+/g, " ")
              .toLowerCase()
          );

          return (
            numbers.every(
              (number, index) => number === index + 1
            ) &&
            new Set(texts).size === 5
          );
        },

        message:
          "Phiên phỏng vấn phải có đúng 5 câu hỏi khác nhau",
      },
    },

    overallScore: {
      type: Number,
      min: 0,
      max: 100,
      default: undefined,
    },

    overallFeedback: {
      type: String,
      default: undefined,
    },

    status: {
      type: String,
      enum: [
        "in_progress",
        "evaluating",
        "completed",
      ],
      default: "in_progress",
      required: true,
    },

    model: {
      type: String,
      required: true,
    },

    evaluationModel: {
      type: String,
      default: undefined,
    },

    promptVersion: {
      type: String,
      required: true,
    },

    evaluationStartedAt: {
      type: Date,
      default: undefined,
    },

    completedAt: {
      type: Date,
      default: undefined,
    },
  },
  {
    timestamps: true,
    collection: "ai_interviews",
  }
);

// Lịch sử luyện phỏng vấn
aiInterviewSchema.index({
  userId: 1,
  type: 1,
  createdAt: -1,
});

// Lịch sử luyện tập theo JD
aiInterviewSchema.index({
  userId: 1,
  type: 1,
  jobId: 1,
  createdAt: -1,
});

// Truy vấn các bộ câu hỏi của nhà tuyển dụng
aiInterviewSchema.index({
  userId: 1,
  type: 1,
  applicationId: 1,
  cvHash: 1,
  jdHash: 1,
  createdAt: -1,
});

export const AIInterview = model<IAIInterview>(
  "AIInterview",
  aiInterviewSchema
);

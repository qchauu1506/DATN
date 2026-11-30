
import {
  Schema,
  model,
  type Types,
} from "mongoose";

export type InterviewResponseStatus =
  | "confirmed"
  | "reschedule_requested";

export interface IInterviewFeedback {
  applicationId: Types.ObjectId;
  candidateId: Types.ObjectId;

  // Dùng để xác định phản hồi thuộc
  // phiên bản lịch phỏng vấn nào.
  scheduleKey: string;

  status: InterviewResponseStatus;

  reason: string;
  proposedTimes: Date[];

  respondedAt: Date;
  createdAt?: Date;
  updatedAt?: Date;
}

const interviewFeedbackSchema =
  new Schema<IInterviewFeedback>(
    {
      applicationId: {
        type: Schema.Types.ObjectId,
        required: true,
        unique: true,
        index: true,
      },

      candidateId: {
        type: Schema.Types.ObjectId,
        required: true,
        index: true,
      },

      scheduleKey: {
        type: String,
        required: true,
      },

      status: {
        type: String,
        enum: [
          "confirmed",
          "reschedule_requested",
        ],
        required: true,
      },

      reason: {
        type: String,
        default: "",
        maxlength: 1000,
      },

      proposedTimes: {
        type: [Date],
        default: [],
      },

      respondedAt: {
        type: Date,
        required: true,
      },
    },
    {
      timestamps: true,
      collection: "interview_feedbacks",
    }
  );

export const InterviewFeedback =
  model<IInterviewFeedback>(
    "InterviewFeedback",
    interviewFeedbackSchema
  );

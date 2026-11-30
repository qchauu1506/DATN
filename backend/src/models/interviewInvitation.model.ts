import { Schema, model, type Types } from "mongoose";

/** Bản sao bất biến của thư mời tại thời điểm Recruiter gửi trong Salio. */
export interface IInterviewInvitation {
  applicationId: Types.ObjectId;
  companyId: Types.ObjectId;
  candidateId: Types.ObjectId;
  templateId: Types.ObjectId;
  scheduleKey: string;
  subject: string;
  body: string;
  sentAt: Date;
  createdAt?: Date;
  updatedAt?: Date;
}

const interviewInvitationSchema = new Schema<IInterviewInvitation>(
  {
    applicationId: {
      type: Schema.Types.ObjectId, required: true, index: true,
      ref: "JobApplication",
    },
    companyId: {
      type: Schema.Types.ObjectId, required: true, index: true,
      ref: "Company",
    },
    candidateId: {
      type: Schema.Types.ObjectId, required: true, index: true,
      ref: "User",
    },
    templateId: {
      type: Schema.Types.ObjectId, required: true,
      ref: "InterviewTemplate",
    },
    scheduleKey: { type: String, required: true },
    subject: { type: String, required: true, maxlength: 200 },
    body: { type: String, required: true, maxlength: 6000 },
    sentAt: { type: Date, required: true, default: Date.now },
  },
  { timestamps: true, collection: "interview_invitations" }
);

// Cùng một phiên bản lịch chỉ được lưu một thư; gửi lại sẽ không ghi đè nội dung cũ.
interviewInvitationSchema.index(
  { applicationId: 1, scheduleKey: 1 },
  { unique: true, name: "uniq_application_interview_schedule_invitation" }
);

export const InterviewInvitation = model<IInterviewInvitation>(
  "InterviewInvitation",
  interviewInvitationSchema
);

import { Schema, model, type Types } from "mongoose";

export interface IInterviewTemplate {
  companyId: Types.ObjectId;
  name: string;
  subject: string;
  body: string;
  isDefault: boolean;
  createdAt?: Date;
  updatedAt?: Date;
}

const interviewTemplateSchema = new Schema<IInterviewTemplate>(
  {
    companyId: {
      type: Schema.Types.ObjectId,
      required: true,
      index: true,
      ref: "Company",
    },
    name: { type: String, required: true, trim: true, maxlength: 100 },
    subject: { type: String, required: true, trim: true, maxlength: 200 },
    body: { type: String, required: true, maxlength: 6000 },
    isDefault: { type: Boolean, default: false },
  },
  { timestamps: true, collection: "interview_templates" }
);

interviewTemplateSchema.index({ companyId: 1, createdAt: -1 });

export const InterviewTemplate = model<IInterviewTemplate>(
  "InterviewTemplate",
  interviewTemplateSchema
);

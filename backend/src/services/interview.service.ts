
import { Types, type HydratedDocument } from "mongoose";

import {
  JobApplication,
  type IApplication,
  type IInterview,
} from "../models/application.model";

import { Company } from "../models/company.model";
import { Job } from "../models/job.model";
import { User } from "../models/user.model";

import {
  findOwnedApplication,
} from "./recruiterApplication.service";

import type {
  InterviewScheduleInput,
  CompleteInterviewInput,
} from "../validators/interview.validator";

// ======================================
// LỖI NGHIỆP VỤ
// ======================================

export class InterviewError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string
  ) {
    super(message);
    this.name = "InterviewError";
  }
}

// ======================================
// HÀM HỖ TRỢ
// ======================================

const formatInterview = (
  app: HydratedDocument<IApplication>
) => {
  const interview = app.interview;

  if (!interview) {
    throw new InterviewError(
      404,
      "Chưa có lịch phỏng vấn"
    );
  }

  return {
    applicationId: String(app._id),
    candidateId: String(app.candidateId),
    jobId: String(app.jobId),

    jobTitle: app.jobTitleSnapshot,
    companyName: app.companyNameSnapshot,
    applicationStatus: app.status,

    interview: {
      scheduledAt: interview.scheduledAt,
      endAt: new Date(
        interview.scheduledAt.getTime() +
          interview.durationMinutes * 60000
      ),
      durationMinutes: interview.durationMinutes,
      mode: interview.mode,
      meetingUrl: interview.meetingUrl,
      address: interview.address,
      note: interview.note,
      status: interview.status,
      result: interview.result ?? null,
      completedAt: interview.completedAt ?? null,
      createdAt: interview.createdAt,
      updatedAt: interview.updatedAt,
    },
  };
};

const requireFutureTime = (
  scheduledAt: string
): Date => {
  const date = new Date(scheduledAt);

  if (
    !Number.isFinite(date.getTime()) ||
    date.getTime() <= Date.now()
  ) {
    throw new InterviewError(
      400,
      "Thời gian phỏng vấn phải ở tương lai"
    );
  }

  return date;
};

const makeInterview = (
  input: InterviewScheduleInput,
  now: Date
): IInterview => ({
  scheduledAt: requireFutureTime(input.scheduledAt),
  durationMinutes: input.durationMinutes,
  mode: input.mode,

  meetingUrl:
    input.mode === "online"
      ? input.meetingUrl ?? ""
      : "",

  address:
    input.mode === "onsite"
      ? input.address ?? ""
      : "",

  note: input.note ?? "",

  status: "scheduled",
  completedAt: null,
  createdAt: now,
  updatedAt: now,
});

// ======================================
// 1. RECRUITER ĐẶT LỊCH
// ======================================

export const scheduleInterview = async (
  recruiterId: string,
  applicationId: string,
  input: InterviewScheduleInput
) => {
  const app = await findOwnedApplication(
    recruiterId,
    applicationId
  );

  if (app.status !== "shortlisted") {
    throw new InterviewError(
      409,
      "Chỉ có thể đặt lịch cho hồ sơ đã qua vòng xét duyệt"
    );
  }

  if (
    app.interview &&
    app.interview.status !== "cancelled"
  ) {
    throw new InterviewError(
      409,
      "Đơn ứng tuyển đã có lịch phỏng vấn"
    );
  }

  const now = new Date();
  const interview = makeInterview(input, now);

  const updated = await JobApplication.findOneAndUpdate(
    {
      _id: app._id,
      companyId: app.companyId,
      jobId: app.jobId,
      status: "shortlisted",
      $or: [
        { interview: { $exists: false } },
        { "interview.status": "cancelled" },
      ],
    },
    {
      $set: {
        interview,
        status: "interviewing",
        statusUpdatedAt: now,
      },
      $push: {
        statusHistory: {
          status: "interviewing",
          changedBy: new Types.ObjectId(recruiterId),
          actorRole: "recruiter",
          changedAt: now,
        },
      },
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!updated) {
    throw new InterviewError(
      409,
      "Trạng thái hồ sơ vừa thay đổi. Vui lòng tải lại"
    );
  }

  return formatInterview(updated);
};

// ======================================
// 2. RECRUITER XEM DANH SÁCH LỊCH
// ======================================

export const listRecruiterInterviews = async (
  recruiterId: string
) => {
  const company = await Company.findOne({
    recruiterId,
  });

  if (!company) {
    throw new InterviewError(
      404,
      "Bạn chưa có hồ sơ công ty"
    );
  }

  const jobs = await Job.find({
    companyId: company._id,
    recruiterId,
  }).select("_id");

  const apps = await JobApplication.find({
    companyId: company._id,
    jobId: { $in: jobs.map((job) => job._id) },
    "interview.scheduledAt": { $exists: true },
  }).sort({
    "interview.scheduledAt": 1,
  }).limit(100);

  const users = await User.find({
    _id: { $in: apps.map((app) => app.candidateId) },
  }).select("fullName email");

  const userMap = new Map(
    users.map((user) => [
      String(user._id),
      {
        fullName: user.fullName,
        email: user.email,
      },
    ])
  );

  return apps.map((app) => ({
    ...formatInterview(app),
    candidate:
      userMap.get(String(app.candidateId)) ?? null,
  }));
};

// ======================================
// 3. RECRUITER XEM CHI TIẾT LỊCH
// ======================================

export const getRecruiterInterview = async (
  recruiterId: string,
  applicationId: string
) => {
  const app = await findOwnedApplication(
    recruiterId,
    applicationId
  );

  return formatInterview(app);
};

// ======================================
// 4. CANDIDATE XEM LỊCH CỦA MÌNH
// ======================================

export const listCandidateInterviews = async (
  candidateId: string
) => {
  const apps = await JobApplication.find({
    candidateId,
    "interview.scheduledAt": { $exists: true },
  }).sort({
    "interview.scheduledAt": 1,
  }).limit(100);

  return apps.map(formatInterview);
};

export const getCandidateInterview = async (
  candidateId: string,
  applicationId: string
) => {
  const app = await JobApplication.findOne({
    _id: applicationId,
    candidateId,
  });

  if (!app) {
    throw new InterviewError(
      404,
      "Không tìm thấy lịch phỏng vấn"
    );
  }

  return formatInterview(app);
};

// ======================================
// 5. RECRUITER ĐỔI LỊCH
// ======================================

export const rescheduleInterview = async (
  recruiterId: string,
  applicationId: string,
  input: InterviewScheduleInput
) => {
  const app = await findOwnedApplication(
    recruiterId,
    applicationId
  );

  if (
    app.status !== "interviewing" ||
    app.interview?.status !== "scheduled"
  ) {
    throw new InterviewError(
      409,
      "Chỉ có thể đổi lịch đang hoạt động"
    );
  }

  const now = new Date();
  const scheduledAt = requireFutureTime(
    input.scheduledAt
  );

  const updated = await JobApplication.findOneAndUpdate(
    {
      _id: app._id,
      companyId: app.companyId,
      jobId: app.jobId,
      status: "interviewing",
      "interview.status": "scheduled",
      "interview.updatedAt": app.interview.updatedAt,
    },
    {
      $set: {
        "interview.scheduledAt": scheduledAt,
        "interview.durationMinutes": input.durationMinutes,
        "interview.mode": input.mode,

        "interview.meetingUrl":
          input.mode === "online"
            ? input.meetingUrl ?? ""
            : "",

        "interview.address":
          input.mode === "onsite"
            ? input.address ?? ""
            : "",

        "interview.note": input.note ?? "",
        "interview.updatedAt": now,
      },
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!updated) {
    throw new InterviewError(
      409,
      "Lịch vừa được thay đổi. Vui lòng tải lại"
    );
  }

  return formatInterview(updated);
};

// ======================================
// 6. RECRUITER HỦY LỊCH
// ======================================

export const cancelInterview = async (
  recruiterId: string,
  applicationId: string
) => {
  const app = await findOwnedApplication(
    recruiterId,
    applicationId
  );

  if (
    app.status !== "interviewing" ||
    app.interview?.status !== "scheduled"
  ) {
    throw new InterviewError(
      409,
      "Không thể hủy lịch này"
    );
  }

  const now = new Date();

  const updated = await JobApplication.findOneAndUpdate(
    {
      _id: app._id,
      companyId: app.companyId,
      jobId: app.jobId,
      status: "interviewing",
      "interview.status": "scheduled",
      "interview.updatedAt": app.interview.updatedAt,
    },
    {
      $set: {
        status: "shortlisted",
        statusUpdatedAt: now,
        "interview.status": "cancelled",
        "interview.updatedAt": now,
      },
      $push: {
        statusHistory: {
          status: "shortlisted",
          changedBy: new Types.ObjectId(recruiterId),
          actorRole: "recruiter",
          changedAt: now,
        },
      },
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!updated) {
    throw new InterviewError(
      409,
      "Lịch vừa được thay đổi. Vui lòng tải lại"
    );
  }

  return formatInterview(updated);
};

// ======================================
// 7. HOÀN TẤT PHỎNG VẤN
// ======================================

export const completeInterview = async (
  recruiterId: string,
  applicationId: string,
  input: CompleteInterviewInput
) => {
  const app = await findOwnedApplication(
    recruiterId,
    applicationId
  );

  if (
    app.status !== "interviewing" ||
    app.interview?.status !== "scheduled"
  ) {
    throw new InterviewError(
      409,
      "Lịch phỏng vấn không ở trạng thái được hoàn tất"
    );
  }

  const now = new Date();

  if (app.interview.scheduledAt > now) {
    throw new InterviewError(
      409,
      "Chưa đến thời gian phỏng vấn"
    );
  }

  const updated = await JobApplication.findOneAndUpdate(
    {
      _id: app._id,
      companyId: app.companyId,
      jobId: app.jobId,
      status: "interviewing",
      "interview.status": "scheduled",
      "interview.updatedAt": app.interview.updatedAt,
      "interview.scheduledAt": { $lte: now },
    },
    {
      $set: {
        status: input.decision,
        statusUpdatedAt: now,
        "interview.status": "completed",
        "interview.result": input.decision,
        "interview.completedAt": now,
        "interview.updatedAt": now,
      },
      $push: {
        statusHistory: {
          status: input.decision,
          changedBy: new Types.ObjectId(recruiterId),
          actorRole: "recruiter",
          changedAt: now,
        },
      },
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!updated) {
    throw new InterviewError(
      409,
      "Không thể hoàn tất vì lịch đã thay đổi"
    );
  }

  return formatInterview(updated);
};

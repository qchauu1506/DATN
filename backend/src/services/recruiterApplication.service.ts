import {
  Types,
  type HydratedDocument,
} from "mongoose";

import {
  JobApplication,
  type IApplication,
  type ApplicationStatus,
} from "../models/application.model";

import { Job } from "../models/job.model";
import { Company } from "../models/company.model";
import { User } from "../models/user.model";

import {
  CandidateProfile,
} from "../models/candidateProfile.model";

import type {
  RecruiterApplicationQuery,
  RecruiterStatusInput,
} from "../validators/recruiterApplication.validator";

// ======================================
// LỖI NGHIỆP VỤ
// ======================================

export class RecruiterApplicationError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string
  ) {
    super(message);
    this.name = "RecruiterApplicationError";
  }
}

// ======================================
// CHUẨN HÓA DỮ LIỆU
// ======================================

const formatApplication = (
  application: HydratedDocument<IApplication>
) => ({
  id: String(application._id),

  candidateId: String(application.candidateId),
  jobId: String(application.jobId),

  jobTitle: application.jobTitleSnapshot,
  companyName: application.companyNameSnapshot,

  cvTitle: application.cvTitleSnapshot,
  cvFileName: application.cvFileNameSnapshot,
  cvFileSize: application.cvSizeSnapshot,

  coverLetter: application.coverLetter,

  status: application.status,
  statusUpdatedAt: application.statusUpdatedAt,

  statusHistory: application.statusHistory.map(
    (item) => ({
      status: item.status,
      actorRole: item.actorRole,
      changedAt: item.changedAt,
    })
  ),

  createdAt: application.createdAt,
  updatedAt: application.updatedAt,
});

// ======================================
// KIỂM TRA QUYỀN SỞ HỮU CÔNG TY
// ======================================

const findRecruiterCompany = async (
  recruiterId: string
) => {
  const company = await Company.findOne({
    recruiterId,
  });

  if (!company) {
    throw new RecruiterApplicationError(
      404,
      "Bạn chưa có hồ sơ công ty"
    );
  }

  return company;
};

// Kiểm tra đơn có thuộc công việc của Recruiter
export const findOwnedApplication = async (
  recruiterId: string,
  applicationId: string
) => {
  const company = await findRecruiterCompany(recruiterId);

  const application = await JobApplication.findOne({
    _id: applicationId,
    companyId: company._id,
  });

  if (!application) {
    throw new RecruiterApplicationError(
      404,
      "Không tìm thấy hồ sơ ứng tuyển"
    );
  }

  // Kiểm tra thêm chủ sở hữu tin tuyển dụng
  const job = await Job.exists({
    _id: application.jobId,
    companyId: company._id,
    recruiterId,
  });

  if (!job) {
    throw new RecruiterApplicationError(
      404,
      "Không tìm thấy hồ sơ ứng tuyển"
    );
  }

  return application;
};

// ======================================
// 1. DANH SÁCH ỨNG VIÊN
// ======================================

export const getRecruiterApplications = async (
  recruiterId: string,
  query: RecruiterApplicationQuery
) => {
  const company = await findRecruiterCompany(recruiterId);

  // Kiểm tra quyền sở hữu nếu lọc theo tin
  if (query.jobId) {
    const ownedJob = await Job.exists({
      _id: query.jobId,
      recruiterId,
      companyId: company._id,
    });

    if (!ownedJob) {
      throw new RecruiterApplicationError(
        404,
        "Không tìm thấy tin tuyển dụng"
      );
    }
  }

  // Chỉ lấy các tin thuộc Recruiter hiện tại
  const jobs = await Job.find({
    recruiterId,
    companyId: company._id,
  }).select("_id");

  const jobIds = query.jobId
    ? [new Types.ObjectId(query.jobId)]
    : jobs.map((job) => job._id);

  const filter = {
    companyId: company._id,
    jobId: { $in: jobIds },
    ...(query.status
      ? { status: query.status }
      : {}),
  };

  const [applications, total] = await Promise.all([
    JobApplication.find(filter)
      .sort({ createdAt: -1, _id: -1 })
      .skip((query.page - 1) * query.limit)
      .limit(query.limit),

    JobApplication.countDocuments(filter),
  ]);

  // Lấy thông tin các ứng viên bằng một truy vấn
  const users = await User.find({
    _id: {
      $in: applications.map((app) => app.candidateId),
    },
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

  return {
    applications: applications.map((app) => ({
      ...formatApplication(app),
      candidate:
        userMap.get(String(app.candidateId)) ?? null,
    })),

    pagination: {
      page: query.page,
      limit: query.limit,
      total,
      totalPages: Math.ceil(total / query.limit),
    },
  };
};

// ======================================
// 2. XEM CHI TIẾT ỨNG VIÊN
// ======================================

export const getRecruiterApplicationDetail = async (
  recruiterId: string,
  applicationId: string
) => {
  const application = await findOwnedApplication(
    recruiterId,
    applicationId
  );

  const [user, profile] = await Promise.all([
    User.findById(application.candidateId)
      .select("fullName email"),

    CandidateProfile.findOne({
      userId: application.candidateId,
    }),
  ]);

  return {
    ...formatApplication(application),

    candidate: {
      id: String(application.candidateId),
      fullName: user?.fullName ?? null,
      email: user?.email ?? null,

      phone: profile?.phone ?? null,
      headline: profile?.headline ?? null,
      location: profile?.location ?? null,

      skills: profile?.skills ?? [],
    },
  };
};

// ======================================
// 3. QUY TẮC CHUYỂN TRẠNG THÁI
// ======================================

const allowedTransitions: Record<
  ApplicationStatus,
  readonly ApplicationStatus[]
> = {
  submitted: [
    "reviewing",
    "shortlisted",
    "rejected",
  ],

  reviewing: [
    "shortlisted",
    "rejected",
  ],

  shortlisted: [
    "interviewing",
    "rejected",
  ],

  interviewing: [
    "hired",
    "rejected",
  ],

  hired: [],
  rejected: [],
  withdrawn: [],
};

// ======================================
// 4. RECRUITER CẬP NHẬT TRẠNG THÁI
// ======================================

export const updateRecruiterApplicationStatus = async (
  recruiterId: string,
  applicationId: string,
  input: RecruiterStatusInput
) => {
  const application = await findOwnedApplication(
    recruiterId,
    applicationId

  );


if (input.status === "interviewing") {
  throw new RecruiterApplicationError(
    409,
    "Hãy đặt lịch phỏng vấn bằng API /api/interviews/recruiter"
  );
}

if (
  application.status === "interviewing" &&
  (input.status === "hired" ||
    input.status === "rejected")
) {
  throw new RecruiterApplicationError(
    409,
    "Hãy hoàn tất phỏng vấn trước khi cập nhật kết quả"
  );
}


  const allowed = allowedTransitions[application.status];

  if (!allowed.includes(input.status)) {
    throw new RecruiterApplicationError(
      409,
      `Không thể chuyển trạng thái từ ${application.status} sang ${input.status}`
    );
  }

  const now = new Date();

  // Cập nhật trạng thái và lịch sử trong
  // cùng một thao tác nguyên tử
  const updated = await JobApplication.findOneAndUpdate(
    {
      _id: application._id,
      companyId: application.companyId,
      jobId: application.jobId,
      status: application.status,
    },
    {
      $set: {
        status: input.status,
        statusUpdatedAt: now,
      },

      $push: {
        statusHistory: {
          status: input.status,
          changedBy: new Types.ObjectId(recruiterId),
          actorRole: "recruiter",
          changedAt: now,
        },
      },
    },
    {
      returnDocument: "after",
      runValidators: true,
    }
  );

  if (!updated) {
    throw new RecruiterApplicationError(
      409,
      "Trạng thái hồ sơ vừa thay đổi. Vui lòng tải lại"
    );
  }

  return formatApplication(updated);
};
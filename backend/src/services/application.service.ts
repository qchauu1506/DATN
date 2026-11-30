import { Types, type HydratedDocument } from "mongoose";
import { pipeline } from "node:stream/promises";

import {
  JobApplication,
  type IApplication,
} from "../models/application.model";

import { Job } from "../models/job.model";
import { Company } from "../models/company.model";
import { CV } from "../models/cv.model";
import { CandidateProfile } from "../models/candidateProfile.model";

import { getCVBucket } from "./cv.service";

import type {
  CreateApplicationInput,
  ApplicationPaginationInput,
} from "../validators/application.validator";

// ======================================
// LỖI NGHIỆP VỤ
// ======================================

export class ApplicationError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string
  ) {
    super(message);
    this.name = "ApplicationError";
  }
}

const isDuplicateKeyError = (error: unknown): boolean =>
  typeof error === "object" &&
  error !== null &&
  "code" in error &&
  error.code === 11000;

// ======================================
// ĐỊNH DẠNG DỮ LIỆU TRẢ VỀ
// ======================================

const formatApplication = (
  app: HydratedDocument<IApplication>
) => ({
  id: String(app._id),

  jobId: String(app.jobId),
  companyId: String(app.companyId),
  cvId: String(app.cvId),

  jobTitle: app.jobTitleSnapshot,
  companyName: app.companyNameSnapshot,

  cvTitle: app.cvTitleSnapshot,
  cvFileName: app.cvFileNameSnapshot,
  cvFileSize: app.cvSizeSnapshot,

  // Thông tin liên hệ tại thời điểm ứng tuyển
  contactSnapshot: app.contactSnapshot
    ? {
      fullName: app.contactSnapshot.fullName ?? "",
      email: app.contactSnapshot.email ?? "",
      phone: app.contactSnapshot.phone ?? "",
      targetLocation:
        app.contactSnapshot.targetLocation ?? "",
    }
    : null,

  coverLetter: app.coverLetter,

  status: app.status,
  statusUpdatedAt: app.statusUpdatedAt,

  statusHistory: app.statusHistory.map((item) => ({
    status: item.status,
    actorRole: item.actorRole,
    changedAt: item.changedAt,
  })),

  // Thông tin lịch phỏng vấn
  interview: app.interview ?? null,

  createdAt: app.createdAt,
  updatedAt: app.updatedAt,
});

// ======================================
// 1. TẠO ĐƠN ỨNG TUYỂN
// ======================================

export const createApplication = async (
  candidateId: string,
  input: CreateApplicationInput
) => {
  // Kiểm tra ứng viên đã có hồ sơ cá nhân
  const candidateProfile = await CandidateProfile.exists({
    userId: candidateId,
  });

  if (!candidateProfile) {
    throw new ApplicationError(
      400,
      "Bạn cần tạo hồ sơ ứng viên trước khi ứng tuyển"
    );
  }

  // ======================================
  // KIỂM TRA TRÙNG ĐƠN ỨNG TUYỂN
  // ======================================

  // Chỉ chặn những đơn chưa được rút
  // Đơn withdrawn không ngăn ứng tuyển lại

  // Chỉ chặn khi ứng viên đã có đơn còn hiệu lực.
  // Đơn rejected hoặc withdrawn không chặn lượt nộp mới.
  const blockingStatuses = [
    "submitted",
    "reviewing",
    "shortlisted",
    "interviewing",
    "hired",
  ] as const;

  const existing = await JobApplication.exists({
    candidateId,
    jobId: input.jobId,
    status: {
      $in: [...blockingStatuses],
    },
  });

  if (existing) {
    throw new ApplicationError(
      409,
      "Bạn đang có đơn ứng tuyển còn hiệu lực "
      + "cho công việc này"
    );
  }


  // ======================================
  // KIỂM TRA TIN TUYỂN DỤNG
  // ======================================

  // Tin phải công khai và còn hạn
  const job = await Job.findOne({
    _id: input.jobId,
    status: "published",
    applicationDeadline: {
      $gt: new Date(),
    },
  });

  if (!job) {
    throw new ApplicationError(
      404,
      "Tin tuyển dụng không tồn tại hoặc đã hết hạn"
    );
  }

  // ======================================
  // KIỂM TRA CÔNG TY
  // ======================================

  const company = await Company.findOne({
    _id: job.companyId,
    recruiterId: job.recruiterId,
  });

  if (!company) {
    throw new ApplicationError(
      409,
      "Thông tin công ty tuyển dụng không hợp lệ"
    );
  }

  // ======================================
  // KIỂM TRA CV
  // ======================================

  // CV phải thuộc ứng viên đang đăng nhập
  const cv = await CV.findOne({
    _id: input.cvId,
    userId: candidateId,
  });

  if (!cv) {
    throw new ApplicationError(
      404,
      "Không tìm thấy CV thuộc tài khoản của bạn"
    );
  }

  // ======================================
  // SAO CHÉP CV TRONG GRIDFS
  // ======================================

  const bucket = getCVBucket();

  // Kiểm tra file PDF gốc còn tồn tại
  const sourceFile = await bucket
    .find({
      _id: cv.fileId,
    })
    .limit(1)
    .next();

  if (!sourceFile) {
    throw new ApplicationError(
      409,
      "File CV không còn trong kho lưu trữ"
    );
  }

  // Tạo file độc lập cho mỗi lần ứng tuyển
  const uploadStream = bucket.openUploadStream(
    "application-cv.pdf",
    {
      metadata: {
        kind: "application-snapshot",
        candidateId,
        jobId: input.jobId,
        sourceCvId: input.cvId,
      },
    }
  );

  const snapshotFileId = uploadStream.id;

  try {
    // Sao chép file bằng luồng
    // Không cần tải toàn bộ PDF vào bộ nhớ
    await pipeline(
      bucket.openDownloadStream(cv.fileId),
      uploadStream
    );
  } catch (error) {
    try {
      await bucket.delete(snapshotFileId);
    } catch {
      // File upload có thể chưa hoàn tất
    }

    console.error(
      "Copy application CV error:",
      error
    );

    throw new ApplicationError(
      500,
      "Không thể sao chép CV. Vui lòng thử lại"
    );
  }

  // ======================================
  // LƯU ĐƠN ỨNG TUYỂN
  // ======================================

  try {
    // Kiểm tra lại hạn và trạng thái
    // sau khi sao chép CV
    const stillOpen = await Job.exists({
      _id: job._id,
      status: "published",
      applicationDeadline: {
        $gt: new Date(),
      },
    });

    if (!stillOpen) {
      throw new ApplicationError(
        409,
        "Tin tuyển dụng đã đóng hoặc hết hạn"
      );
    }

    // Kiểm tra lại đơn trùng

    // Kiểm tra lại trước khi lưu đơn mới.
    // Chỉ chặn đơn đang có hiệu lực.
    const duplicate = await JobApplication.exists({
      candidateId,
      jobId: job._id,
      status: {
        $in: [
          "submitted",
          "reviewing",
          "shortlisted",
          "interviewing",
          "hired",
        ],
      },
    });

    if (duplicate) {
      throw new ApplicationError(
        409,
        "Bạn đang có đơn ứng tuyển còn hiệu lực "
        + "cho công việc này"
      );
    }


    const now = new Date();

    // Tạo đơn mới, không ghi đè đơn đã rút
    const application = await JobApplication.create({
      candidateId: new Types.ObjectId(candidateId),

      jobId: job._id,
      companyId: company._id,

      // CV ban đầu
      cvId: cv._id,

      // Bản sao CV tại thời điểm ứng tuyển
      cvSnapshotFileId: snapshotFileId,
      cvTitleSnapshot: cv.title,
      cvFileNameSnapshot: cv.originalFileName,
      cvSizeSnapshot: cv.fileSize,

      // Tên công việc và công ty
      jobTitleSnapshot: job.title,
      companyNameSnapshot: company.name,

      // Thông tin liên hệ tại thời điểm ứng tuyển
      contactSnapshot: input.contactSnapshot
        ? {
          fullName:
            input.contactSnapshot.fullName.trim(),

          email:
            input.contactSnapshot.email
              .trim()
              .toLowerCase(),

          phone:
            input.contactSnapshot.phone.trim(),

          targetLocation:
            input.contactSnapshot.targetLocation
              ?.trim() ?? "",
        }
        : undefined,

      // Thư giới thiệu
      coverLetter: input.coverLetter ?? "",

      // Trạng thái ban đầu
      status: "submitted",
      statusUpdatedAt: now,

      // Lịch sử của đơn ứng tuyển mới
      statusHistory: [
        {
          status: "submitted",
          changedBy: new Types.ObjectId(candidateId),
          actorRole: "candidate",
          changedAt: now,
        },
      ],
    });

    return formatApplication(application);

  } catch (error) {
    // Xóa bản sao CV nếu tạo đơn thất bại
    try {
      await bucket.delete(snapshotFileId);
    } catch (cleanupError) {
      console.error(
        "Application CV cleanup error:",
        cleanupError
      );
    }

    // Xử lý khi có nhiều request ứng tuyển đồng thời
    if (isDuplicateKeyError(error)) {
      console.error(
        "[APPLICATION] Duplicate index:",
        error
      );

      throw new ApplicationError(
        409,
        "Không thể tạo đơn do ràng buộc trùng dữ liệu. "
        + "Vui lòng kiểm tra index Application."
      );
    }
    throw error;
  }
};

// ======================================
// 2. DANH SÁCH ĐƠN CỦA ỨNG VIÊN
// ======================================

export const getMyApplications = async (
  candidateId: string,
  input: ApplicationPaginationInput
) => {
  const { page, limit } = input;

  // Giữ lại tất cả đơn, kể cả đơn đã rút
  const filter = {
    candidateId,
  };

  const [applications, total] = await Promise.all([
    JobApplication.find(filter)
      .sort({
        createdAt: -1,
        _id: -1,
      })
      .skip((page - 1) * limit)
      .limit(limit),

    JobApplication.countDocuments(filter),
  ]);

  return {
    applications: applications.map(formatApplication),

    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    },
  };
};

// ======================================
// 3. TÌM ĐƠN ỨNG TUYỂN CỦA MÌNH
// ======================================

export const findMyApplication = async (
  candidateId: string,
  applicationId: string
) => {
  const application = await JobApplication.findOne({
    _id: applicationId,
    candidateId,
  });

  if (!application) {
    throw new ApplicationError(
      404,
      "Không tìm thấy đơn ứng tuyển"
    );
  }

  return application;
};

// ======================================
// 4. XEM CHI TIẾT ĐƠN ỨNG TUYỂN
// ======================================

export const getMyApplication = async (
  candidateId: string,
  applicationId: string
) => {
  const application = await findMyApplication(
    candidateId,
    applicationId
  );

  return formatApplication(application);
};

// ======================================
// 5. RÚT ĐƠN ỨNG TUYỂN
// ======================================

export const withdrawMyApplication = async (
  candidateId: string,
  applicationId: string
) => {
  // Kiểm tra đơn thuộc ứng viên
  const existing = await JobApplication.findOne({
    _id: applicationId,
    candidateId,
  });

  if (!existing) {
    throw new ApplicationError(
      404,
      "Không tìm thấy đơn ứng tuyển"
    );
  }

  // Những trạng thái được phép rút
  const withdrawable = [
    "submitted",
    "reviewing",
    "shortlisted",
    "interviewing",
  ];

  if (!withdrawable.includes(existing.status)) {
    throw new ApplicationError(
      409,
      "Đơn ứng tuyển đã kết thúc hoặc đã được rút"
    );
  }

  const now = new Date();

  // Dữ liệu cập nhật khi rút hồ sơ
  const setData: Record<string, unknown> = {
    status: "withdrawn",
    statusUpdatedAt: now,
  };

  // Kiểm tra có lịch phỏng vấn đang chờ không
  const hasScheduledInterview =
    existing.interview?.status === "scheduled";

  // Nếu có lịch phỏng vấn thì hủy lịch
  if (hasScheduledInterview) {
    setData["interview.status"] = "cancelled";
    setData["interview.updatedAt"] = now;
  }

  // Cập nhật có điều kiện để tránh xung đột
  const updated = await JobApplication.findOneAndUpdate(
    {
      _id: applicationId,
      candidateId,
      status: existing.status,

      ...(hasScheduledInterview
        ? {
          "interview.status": "scheduled",
        }
        : {
          "interview.status": {
            $ne: "scheduled",
          },
        }),
    },

    {
      $set: setData,

      $push: {
        statusHistory: {
          status: "withdrawn",
          changedBy: new Types.ObjectId(candidateId),
          actorRole: "candidate",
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
    throw new ApplicationError(
      409,
      "Trạng thái hồ sơ vừa thay đổi. Vui lòng thử lại"
    );
  }

  // Không xóa đơn và CV snapshot
  // Ứng viên có thể tạo đơn mới sau khi rút
  return formatApplication(updated);
};
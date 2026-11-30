
import {
  Types,
  type HydratedDocument,
  type QueryFilter,
} from "mongoose";

import {
  Report,
  type IReport,
  type ReportStatus,
} from "../models/report.model";

import { Company } from "../models/company.model";
import { Job } from "../models/job.model";
import { User } from "../models/user.model";

import type {
  CreateReportInput,
  ReportPaginationInput,
  AdminReportQueryInput,
  UpdateReportStatusInput,
} from "../validators/report.validator";

// ======================================
// LỖI NGHIỆP VỤ
// ======================================

export class ReportError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string
  ) {
    super(message);
    this.name = "ReportError";
  }
}

const isDuplicateKey = (error: unknown) =>
  typeof error === "object" &&
  error !== null &&
  "code" in error &&
  error.code === 11000;

// ======================================
// ĐỊNH DẠNG DỮ LIỆU
// ======================================

// Thông tin dành cho người gửi báo cáo
const formatMyReport = (
  report: HydratedDocument<IReport>
) => ({
  id: String(report._id),
  targetType: report.targetType,
  targetId: String(report.targetId),
  reason: report.reason,
  description: report.description,
  status: report.status,
  createdAt: report.createdAt,
  updatedAt: report.updatedAt,
});

// Thông tin đầy đủ dành cho Admin
const formatAdminReport = (
  report: HydratedDocument<IReport>
) => ({
  ...formatMyReport(report),
  reporterId: String(report.reporterId),
  adminNote: report.adminNote,
  handledBy: report.handledBy
    ? String(report.handledBy)
    : null,
  handledAt: report.handledAt,
});

// ======================================
// 1. GỬI BÁO CÁO VI PHẠM
// ======================================

export const createReport = async (
  reporterId: string,
  input: CreateReportInput
) => {
  if (input.targetType === "job") {
    const job = await Job.findById(
      input.targetId
    ).select("recruiterId status");

    // Không báo cáo tin nháp chưa công khai
    if (!job || job.status === "draft") {
      throw new ReportError(
        404,
        "Không tìm thấy tin tuyển dụng có thể báo cáo"
      );
    }

    if (String(job.recruiterId) === reporterId) {
      throw new ReportError(
        403,
        "Không thể báo cáo tin của chính mình"
      );
    }
  } else {
    const company = await Company.findById(
      input.targetId
    ).select("recruiterId");

    if (!company) {
      throw new ReportError(
        404,
        "Không tìm thấy công ty"
      );
    }

    if (String(company.recruiterId) === reporterId) {
      throw new ReportError(
        403,
        "Không thể báo cáo công ty của chính mình"
      );
    }
  }

  try {
    const report = await Report.create({
      reporterId: new Types.ObjectId(reporterId),
      targetType: input.targetType,
      targetId: new Types.ObjectId(input.targetId),
      reason: input.reason,
      description: input.description,
      status: "pending",
      adminNote: "",
      handledBy: null,
      handledAt: null,
    });

    return formatMyReport(report);
  } catch (error) {
    if (isDuplicateKey(error)) {
      throw new ReportError(
        409,
        "Bạn đã gửi báo cáo cho đối tượng này"
      );
    }

    throw error;
  }
};

// ======================================
// 2. XEM BÁO CÁO CỦA MÌNH
// ======================================

export const getMyReports = async (
  reporterId: string,
  input: ReportPaginationInput
) => {
  const filter = {
    reporterId: new Types.ObjectId(reporterId),
  };

  const [reports, total] = await Promise.all([
    Report.find(filter)
      .sort({ createdAt: -1, _id: -1 })
      .skip((input.page - 1) * input.limit)
      .limit(input.limit),

    Report.countDocuments(filter),
  ]);

  return {
    reports: reports.map(formatMyReport),
    pagination: {
      page: input.page,
      limit: input.limit,
      total,
      totalPages: Math.ceil(
        total / input.limit
      ),
    },
  };
};

// ======================================
// 3. ADMIN XEM DANH SÁCH BÁO CÁO
// ======================================

export const getAdminReports = async (
  input: AdminReportQueryInput
) => {
  const filter: QueryFilter<IReport> = {};

  if (input.status) {
    filter.status = input.status;
  }

  if (input.targetType) {
    filter.targetType = input.targetType;
  }

  const [reports, total] = await Promise.all([
    Report.find(filter)
      .sort({ createdAt: -1, _id: -1 })
      .skip((input.page - 1) * input.limit)
      .limit(input.limit),

    Report.countDocuments(filter),
  ]);

  return {
    reports: reports.map(formatAdminReport),
    pagination: {
      page: input.page,
      limit: input.limit,
      total,
      totalPages: Math.ceil(
        total / input.limit
      ),
    },
  };
};

// ======================================
// 4. ADMIN XEM CHI TIẾT
// ======================================

export const getAdminReportDetail = async (
  reportId: string
) => {
  const report = await Report.findById(reportId);

  if (!report) {
    throw new ReportError(
      404,
      "Không tìm thấy báo cáo"
    );
  }

  const reporter = await User.findById(
    report.reporterId
  ).select("fullName email role");

  let target: Record<string, unknown> | null = null;

  if (report.targetType === "job") {
    const job = await Job.findById(
      report.targetId
    ).select("title status companyId");

    if (job) {
      target = {
        id: String(job._id),
        title: job.title,
        status: job.status,
        companyId: String(job.companyId),
      };
    }
  } else {
    const company = await Company.findById(
      report.targetId
    ).select("name status");

    if (company) {
      target = {
        id: String(company._id),
        name: company.name,
        status: company.status ?? "active",
      };
    }
  }

  return {
    ...formatAdminReport(report),

    reporter: reporter
      ? {
          id: String(reporter._id),
          fullName: reporter.fullName,
          email: reporter.email,
          role: reporter.role,
        }
      : null,

    target,
  };
};

// ======================================
// 5. QUY TẮC XỬ LÝ BÁO CÁO
// ======================================

const allowedTransitions: Record<
  ReportStatus,
  readonly ReportStatus[]
> = {
  pending: [
    "reviewing",
    "resolved",
    "dismissed",
  ],

  reviewing: [
    "resolved",
    "dismissed",
  ],

  resolved: [],
  dismissed: [],
};

// ======================================
// 6. ADMIN CẬP NHẬT BÁO CÁO
// ======================================

export const updateAdminReportStatus = async (
  adminId: string,
  reportId: string,
  input: UpdateReportStatusInput
) => {
  const report = await Report.findById(reportId);

  if (!report) {
    throw new ReportError(
      404,
      "Không tìm thấy báo cáo"
    );
  }

  if (
    !allowedTransitions[report.status].includes(
      input.status
    )
  ) {
    throw new ReportError(
      409,
      "Không thể chuyển sang trạng thái này"
    );
  }

  const isFinal =
    input.status === "resolved" ||
    input.status === "dismissed";

  const now = new Date();

  const updated = await Report.findOneAndUpdate(
    {
      _id: reportId,
      status: report.status,
    },
    {
      $set: {
        status: input.status,
        adminNote:
          input.adminNote ?? report.adminNote,
        handledBy: new Types.ObjectId(adminId),
        handledAt: isFinal ? now : null,
      },
    },
    {
      returnDocument: "after",
      runValidators: true,
    }
  );

  if (!updated) {
    throw new ReportError(
      409,
      "Báo cáo vừa được cập nhật. Vui lòng tải lại"
    );
  }

  return formatAdminReport(updated);
};

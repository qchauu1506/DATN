
import {
  Types,
  type QueryFilter,
  type HydratedDocument,
} from "mongoose";

import { Job } from "../models/job.model";
import type { IJob } from "../models/job.model";

import { Company } from "../models/company.model";
import { JobCategory } from "../models/jobCategory.model";
import { AdminRemovedJob } from "../models/adminRemovedJob.model";

import { createJobSchema } from "../validators/job.validator";

import type {
  CreateJobInput,
  UpdateJobInput,
  PaginationInput,
  SearchJobsInput,
} from "../validators/job.validator";

// ======================================
// LỖI NGHIỆP VỤ
// ======================================

export class JobError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string
  ) {
    super(message);
    this.name = "JobError";
  }
}

// ======================================
// HÀM HỖ TRỢ
// ======================================

const formatJob = (job: HydratedDocument<IJob>) => ({
  id: String(job._id),
  companyId: String(job.companyId),
  categoryId: String(job.categoryId),

  title: job.title,
  description: job.description,
  requirements: job.requirements,
  benefits: job.benefits,

  location: job.location,
  workplaceType: job.workplaceType,
  employmentType: job.employmentType,
  experienceLevel: job.experienceLevel,

  salaryMin: job.salaryMin ?? null,
  salaryMax: job.salaryMax ?? null,
  salaryNegotiable: job.salaryNegotiable,

  hiringCount: job.hiringCount,
  applicationDeadline: job.applicationDeadline,
  isExpired: job.applicationDeadline <= new Date(),

  status: job.status,
  publishedAt: job.publishedAt,
  createdAt: job.createdAt,
  updatedAt: job.updatedAt,
});

// Kiểm tra danh mục đang hoạt động
const ensureActiveCategory = async (
  categoryId: string
): Promise<void> => {
  const category = await JobCategory.exists({
    _id: categoryId,
    isActive: true,
  });

  if (!category) {
    throw new JobError(
      400,
      "Danh mục công việc không tồn tại hoặc đã bị ẩn"
    );
  }
};

// Chống ký tự đặc biệt trong biểu thức tìm kiếm
const escapeRegex = (value: string): string =>
  value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

// Thông tin phân trang
const getPagination = (
  page: number,
  limit: number,
  total: number
) => ({
  page,
  limit,
  total,
  totalPages: Math.ceil(total / limit),
});

// ======================================
// 1. TẠO BẢN NHÁP TUYỂN DỤNG
// ======================================

export const createJob = async (
  recruiterId: string,
  input: CreateJobInput
) => {
  const company = await Company.findOne({
    recruiterId,
  });

  if (!company) {
    throw new JobError(
      400,
      "Bạn cần tạo hồ sơ công ty trước khi đăng tuyển"
    );
  }

  if (company.status === "suspended") {
  throw new JobError(
    403,
    "Công ty đang bị tạm khóa, không thể đăng tin tuyển dụng"
  );
}

  await ensureActiveCategory(input.categoryId);

  const job = await Job.create({
    ...input,

    recruiterId: new Types.ObjectId(recruiterId),
    companyId: company._id,
    categoryId: new Types.ObjectId(input.categoryId),

    benefits: input.benefits ?? "",
    salaryMin: input.salaryMin ?? null,
    salaryMax: input.salaryMax ?? null,
    salaryNegotiable: input.salaryNegotiable ?? false,
    hiringCount: input.hiringCount ?? 1,

    applicationDeadline: new Date(
      input.applicationDeadline
    ),

    status: "draft",
    publishedAt: null,
  });

  return formatJob(job);
};

// ======================================
// 2. DANH SÁCH TIN CỦA RECRUITER
// ======================================

export const getMyJobs = async (
  recruiterId: string,
  pagination: PaginationInput
) => {
  const { page, limit } = pagination;

  const filter = { recruiterId };

  const [jobs, total] = await Promise.all([
    Job.find(filter)
      .sort({ createdAt: -1 })
      .skip((page - 1) * limit)
      .limit(limit),

    Job.countDocuments(filter),
  ]);

  return {
    jobs: jobs.map(formatJob),
    pagination: getPagination(page, limit, total),
  };
};

// ======================================
// 3. XEM CHI TIẾT TIN CỦA RECRUITER
// ======================================

export const getMyJob = async (
  recruiterId: string,
  jobId: string
) => {
  const job = await Job.findOne({
    _id: jobId,
    recruiterId,
  });

  if (!job) {
    throw new JobError(404, "Không tìm thấy tin tuyển dụng");
  }

  return formatJob(job);
};

// ======================================
// 4. CHỈNH SỬA TIN
// ======================================

export const updateJob = async (
  recruiterId: string,
  jobId: string,
  input: UpdateJobInput
) => {
  const job = await Job.findOne({
    _id: jobId,
    recruiterId,
  });

  if (!job) {
    throw new JobError(404, "Không tìm thấy tin tuyển dụng");
  }

  // Tin closed có thể cập nhật để tuyển lại.
  // Riêng tin vi phạm đã bị Admin gỡ phải giữ nguyên để đối chiếu báo cáo.
  if (await AdminRemovedJob.exists({ jobId: job._id })) {
    throw new JobError(
      403,
      "Tin đã bị Admin gỡ vì vi phạm, không được chỉnh sửa hoặc đăng lại"
    );
  }

  // Ghép dữ liệu mới với dữ liệu hiện tại
  // để kiểm tra những điều kiện liên quan nhau
  const combined = {
    title: input.title ?? job.title,
    categoryId:
      input.categoryId ?? String(job.categoryId),

    description:
      input.description ?? job.description,
    requirements:
      input.requirements ?? job.requirements,
    benefits: input.benefits ?? job.benefits,

    location: input.location ?? job.location,
    workplaceType:
      input.workplaceType ?? job.workplaceType,
    employmentType:
      input.employmentType ?? job.employmentType,
    experienceLevel:
      input.experienceLevel ?? job.experienceLevel,

    salaryMin:
      input.salaryMin === undefined
        ? job.salaryMin
        : input.salaryMin,

    salaryMax:
      input.salaryMax === undefined
        ? job.salaryMax
        : input.salaryMax,

    salaryNegotiable:
      input.salaryNegotiable ?? job.salaryNegotiable,

    hiringCount:
      input.hiringCount ?? job.hiringCount,

    applicationDeadline:
      input.applicationDeadline ??
      job.applicationDeadline.toISOString(),
  };

  const validation = createJobSchema.safeParse(
    combined
  );

  if (!validation.success) {
    throw new JobError(
      400,
      validation.error.issues[0]?.message ??
        "Dữ liệu cập nhật không hợp lệ"
    );
  }

  // Tin đang công khai phải còn hạn ứng tuyển
  const newDeadline = new Date(
    validation.data.applicationDeadline
  );

  if (
    job.status === "published" &&
    newDeadline <= new Date()
  ) {
    throw new JobError(
      400,
      "Hạn ứng tuyển phải ở thời điểm tương lai"
    );
  }

  if (input.categoryId !== undefined) {
    await ensureActiveCategory(input.categoryId);
  }

  // Chỉ cập nhật các trường do người dùng gửi lên
  const updateData: Record<string, unknown> = {
    ...input,
  };

  if (input.categoryId !== undefined) {
    updateData.categoryId = new Types.ObjectId(
      input.categoryId
    );
  }

  if (input.applicationDeadline !== undefined) {
    updateData.applicationDeadline = newDeadline;
  }

  const updatedJob = await Job.findOneAndUpdate(
    {
      _id: jobId,
      recruiterId,
      status: job.status,
    },
    {
      $set: updateData,
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!updatedJob) {
    throw new JobError(
      409,
      "Trạng thái tin đã thay đổi. Vui lòng thử lại"
    );
  }

  return formatJob(updatedJob);
};

// ======================================
// 5. XUẤT BẢN TIN
// ======================================

export const publishJob = async (
  recruiterId: string,
  jobId: string
) => {

  const job = await Job.findOne({
    _id: jobId,
    recruiterId,
  });

  

  if (!job) {
    throw new JobError(404, "Không tìm thấy tin tuyển dụng");
  }

  if (job.status !== "draft" && job.status !== "closed") {
    throw new JobError(
      409,
      "Chỉ có thể đăng tin nháp hoặc đăng lại tin đã đóng"
    );
  }

  // Không được đăng lại tin do Admin gỡ để xử lý vi phạm.
  if (await AdminRemovedJob.exists({ jobId: job._id })) {
    throw new JobError(
      403,
      "Tin đã bị Admin gỡ vì vi phạm, không thể đăng lại"
    );
  }

  // Kiểm tra lại nội dung hiện có trước mỗi lần xuất bản/đăng lại.
  // Tin đã đóng có thể được sửa trước, rồi mới đăng lại.
  const validation = createJobSchema.safeParse({
    title: job.title,
    categoryId: String(job.categoryId),
    description: job.description,
    requirements: job.requirements,
    benefits: job.benefits,
    location: job.location,
    workplaceType: job.workplaceType,
    employmentType: job.employmentType,
    experienceLevel: job.experienceLevel,
    salaryMin: job.salaryMin ?? null,
    salaryMax: job.salaryMax ?? null,
    salaryNegotiable: job.salaryNegotiable,
    hiringCount: job.hiringCount,
    applicationDeadline: job.applicationDeadline.toISOString(),
  });
  if (!validation.success) {
    const issue = validation.error.issues[0];
    throw new JobError(
      400,
      `Tin chưa đủ điều kiện đăng: ${issue?.path.join(".") || "dữ liệu"} - ${issue?.message || "không hợp lệ"}`
    );
  }

  const activeCompany = await Company.exists({
    _id: job.companyId,
    recruiterId,
    status: { $ne: "suspended" },
  });

  if (!activeCompany) {
    throw new JobError(
      403,
      "Công ty đang bị tạm khóa, không thể xuất bản tin"
    );
  }

  const now = new Date();

  if (job.applicationDeadline <= now) {
    throw new JobError(
      400,
      "Hạn ứng tuyển phải ở thời điểm tương lai"
    );
  }

  await ensureActiveCategory(
    String(job.categoryId)
  );

  const company = await Company.exists({
    _id: job.companyId,
    recruiterId,
  });

  if (!company) {
    throw new JobError(
      400,
      "Hồ sơ công ty không còn hợp lệ"
    );
  }

  const updatedJob = await Job.findOneAndUpdate(
    {
      _id: jobId,
      recruiterId,
      status: job.status, // Chấp nhận draft hoặc closed, kiểm tra chống cập nhật đồng thời.
      applicationDeadline: { $gt: now },
    },
    {
      $set: {
        status: "published",
        publishedAt: now,
      },
    },
    {
      new: true,
      runValidators: true,
    }
  );
  

  if (!updatedJob) {
    throw new JobError(
      409,
      "Không thể xuất bản. Vui lòng kiểm tra lại tin"
    );
  }

  return formatJob(updatedJob);
};

// ======================================
// 6. ĐÓNG TIN TUYỂN DỤNG
// ======================================

export const closeJob = async (
  recruiterId: string,
  jobId: string
) => {
  const job = await Job.findOne({
    _id: jobId,
    recruiterId,
  });

  if (!job) {
    throw new JobError(404, "Không tìm thấy tin tuyển dụng");
  }

  if (job.status !== "published") {
    throw new JobError(
      409,
      "Chỉ có thể đóng tin đã xuất bản"
    );
  }

  const updatedJob = await Job.findOneAndUpdate(
    {
      _id: jobId,
      recruiterId,
      status: "published",
    },
    {
      $set: { status: "closed" },
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!updatedJob) {
    throw new JobError(
      409,
      "Trạng thái tin đã thay đổi"
    );
  }

  return formatJob(updatedJob);
};

// ======================================
// 7. XÓA BẢN NHÁP
// ======================================

export const deleteDraftJob = async (
  recruiterId: string,
  jobId: string
) => {
  const job = await Job.findOne({
    _id: jobId,
    recruiterId,
  });

  if (!job) {
    throw new JobError(404, "Không tìm thấy tin tuyển dụng");
  }

  if (job.status !== "draft") {
    throw new JobError(
      409,
      "Chỉ được xóa tin ở trạng thái nháp"
    );
  }

  const result = await Job.deleteOne({
    _id: jobId,
    recruiterId,
    status: "draft",
  });

  if (result.deletedCount !== 1) {
    throw new JobError(
      409,
      "Không thể xóa vì trạng thái tin đã thay đổi"
    );
  }

  return { deleted: true };
};

// ======================================
// 8. TÌM KIẾM TIN CÔNG KHAI
// ======================================

export const searchPublicJobs = async (
  input: SearchJobsInput
) => {
  const { page, limit } = input;

  // Chỉ hiển thị tin đã xuất bản và còn hạn
  // Không công khai tin thuộc công ty bị khóa.
  const activeCompanyIds = (await Company.distinct("_id", {
    status: { $ne: "suspended" },
  })) as Types.ObjectId[];

  const filter: QueryFilter<IJob> = {
    status: "published",
    applicationDeadline: { $gt: new Date() },
    companyId: { $in: activeCompanyIds },
  };

  if (input.categoryId) {
  filter.categoryId = new Types.ObjectId(input.categoryId);
}

  if (input.employmentType) {
    filter.employmentType = input.employmentType;
  }

  if (input.workplaceType) {
    filter.workplaceType = input.workplaceType;
  }

  if (input.keyword) {
    filter.title = {
      $regex: escapeRegex(input.keyword),
      $options: "i",
    };
  }

  if (input.location) {
    filter.location = {
      $regex: escapeRegex(input.location),
      $options: "i",
    };
  }

  const [jobs, total] = await Promise.all([
    Job.find(filter)
      .sort({ publishedAt: -1, _id: -1 })
      .skip((page - 1) * limit)
      .limit(limit),

    Job.countDocuments(filter),
  ]);

  // Lấy thông tin công ty bằng một truy vấn
  const companies = await Company.find({
    _id: { $in: jobs.map((job) => job.companyId) },
  }).select("name logoUrl industry");

  const companyMap = new Map(
    companies.map((company) => [
      String(company._id),
      {
        name: company.name,
        logoUrl: company.logoUrl ?? null,
        industry: company.industry,
      },
    ])
  );

  return {
    jobs: jobs.map((job) => ({
      ...formatJob(job),
      company:
        companyMap.get(String(job.companyId)) ?? null,
    })),
    pagination: getPagination(page, limit, total),
  };
};

// ======================================
// 9. CHI TIẾT TIN CÔNG KHAI
// ======================================

export const getPublicJob = async (jobId: string) => {
  const job = await Job.findOne({
    _id: jobId,
    status: "published",
    applicationDeadline: { $gt: new Date() },
  });

  if (!job) {
    throw new JobError(
      404,
      "Tin tuyển dụng không tồn tại hoặc không còn hiển thị"
    );
  }

  const [company, category] = await Promise.all([
    Company.findById(job.companyId),
    JobCategory.findById(job.categoryId),
  ]);

  if (!company || company.status === "suspended") {
    throw new JobError(
      404,
      "Tin tuyển dụng không còn hiển thị"
    );
  }

  return {
    ...formatJob(job),
    company: {
      id: String(company._id),
      name: company.name,
      logoUrl: company.logoUrl ?? null,
      industry: company.industry,
      address: company.address,
      website: company.website ?? "",
    },
    category: category
      ? {
          id: String(category._id),
          name: category.name,
          slug: category.slug,
        }
      : null,
  };
};

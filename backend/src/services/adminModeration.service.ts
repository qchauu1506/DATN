
import { Types, type HydratedDocument } from "mongoose";

import { Company } from "../models/company.model";
import { Job, type IJob } from "../models/job.model";
import { JobCategory } from "../models/jobCategory.model";
import { User } from "../models/user.model";

import type {
  AdminCompanyQuery,
  CompanyModerationInput,
  AdminJobQuery,
  CloseJobInput,
  CreateAdminCategoryInput,
  UpdateAdminCategoryInput,
  AdminCategoryQuery,
} from "../validators/adminModeration.validator";

// ======================================
// LỖI NGHIỆP VỤ
// ======================================

export class AdminModerationError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string
  ) {
    super(message);
    this.name = "AdminModerationError";
  }
}

const isDuplicateKey = (error: unknown): boolean =>
  typeof error === "object" &&
  error !== null &&
  "code" in error &&
  error.code === 11000;

const escapeRegex = (value: string): string =>
  value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

const paginationResult = (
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
// ĐỊNH DẠNG KẾT QUẢ
// ======================================

type CompanyView = {
  _id: unknown;
  recruiterId: unknown;
  name: string;
  industry: string;
  companySize?: string | null;
  address: string;
  description?: string | null;
  website?: string | null;
  logoUrl?: string | null;
  status?: "active" | "suspended";
  moderationReason?: string;
  moderatedAt?: Date | null;
  moderatedBy?: unknown;
  createdAt?: Date;
  updatedAt?: Date;
};

const formatCompany = (company: CompanyView) => ({
  id: String(company._id),
  recruiterId: String(company.recruiterId),
  name: company.name,
  industry: company.industry,
  companySize: company.companySize ?? null,
  address: company.address,
  description: company.description ?? "",
  website: company.website ?? "",
  logoUrl: company.logoUrl ?? null,
  status: company.status ?? "active",
  moderationReason: company.moderationReason ?? "",
  moderatedAt: company.moderatedAt ?? null,
  moderatedBy: company.moderatedBy
    ? String(company.moderatedBy)
    : null,
  createdAt: company.createdAt,
  updatedAt: company.updatedAt,
});

const formatJob = (job: HydratedDocument<IJob>) => ({
  id: String(job._id),
  recruiterId: String(job.recruiterId),
  companyId: String(job.companyId),
  categoryId: String(job.categoryId),
  title: job.title,
  description: job.description,
  requirements: job.requirements,
  benefits: job.benefits,
  location: job.location,
  status: job.status,
  workplaceType: job.workplaceType,
  employmentType: job.employmentType,
  experienceLevel: job.experienceLevel,
  salaryMin: job.salaryMin,
  salaryMax: job.salaryMax,
  salaryNegotiable: job.salaryNegotiable,
  hiringCount: job.hiringCount,
  applicationDeadline: job.applicationDeadline,
  publishedAt: job.publishedAt,
  closedByAdminReason: job.closedByAdminReason ?? "",
  closedByAdminAt: job.closedByAdminAt ?? null,
  closedByAdminId: job.closedByAdminId
    ? String(job.closedByAdminId)
    : null,
  createdAt: job.createdAt,
  updatedAt: job.updatedAt,
});

type CategoryView = {
  _id: unknown;
  name: string;
  slug: string;
  isActive: boolean;
  createdAt?: Date;
  updatedAt?: Date;
};

const formatCategory = (category: CategoryView) => ({
  id: String(category._id),
  name: category.name,
  slug: category.slug,
  isActive: category.isActive,
  createdAt: category.createdAt,
  updatedAt: category.updatedAt,
});

// ======================================
// PHẦN A. QUẢN LÝ CÔNG TY
// ======================================

// 1. Danh sách công ty
export const listAdminCompanies = async (
  input: AdminCompanyQuery
) => {
  const keyword = input.keyword?.trim();

  const filter = {
    ...(input.status === "suspended"
      ? { status: "suspended" as const }
      : input.status === "active"
        ? { status: { $ne: "suspended" as const } }
        : {}),

    ...(keyword
      ? {
          $or: [
            {
              name: new RegExp(
                escapeRegex(keyword),
                "i"
              ),
            },
            {
              industry: new RegExp(
                escapeRegex(keyword),
                "i"
              ),
            },
          ],
        }
      : {}),
  };

  const [companies, total] = await Promise.all([
    Company.find(filter)
      .sort({ _id: -1 })
      .skip((input.page - 1) * input.limit)
      .limit(input.limit),

    Company.countDocuments(filter),
  ]);

  return {
    companies: companies.map(formatCompany),
    pagination: paginationResult(
      input.page,
      input.limit,
      total
    ),
  };
};

// 2. Chi tiết công ty
export const getAdminCompany = async (
  companyId: string
) => {
  const company = await Company.findById(companyId);

  if (!company) {
    throw new AdminModerationError(
      404,
      "Không tìm thấy công ty"
    );
  }

  const [recruiter, totalJobs, publishedJobs] =
    await Promise.all([
      User.findById(company.recruiterId)
        .select("fullName email status"),

      Job.countDocuments({
        companyId: company._id,
      }),

      Job.countDocuments({
        companyId: company._id,
        status: "published",
      }),
    ]);

  return {
    ...formatCompany(company),
    recruiter: recruiter
      ? {
          id: String(recruiter._id),
          fullName: recruiter.fullName,
          email: recruiter.email,
          status: recruiter.status,
        }
      : null,
    totalJobs,
    publishedJobs,
  };
};

// 3. Tạm khóa / mở lại công ty
export const moderateCompany = async (
  adminId: string,
  companyId: string,
  input: CompanyModerationInput
) => {
  const company = await Company.findById(companyId);

  if (!company) {
    throw new AdminModerationError(
      404,
      "Không tìm thấy công ty"
    );
  }

  const currentStatus = company.status ?? "active";

  if (currentStatus === input.status) {
    throw new AdminModerationError(
      409,
      "Công ty đã ở trạng thái này"
    );
  }

  // Điều kiện trạng thái ngăn cập nhật trùng.
  // $ne cũng hỗ trợ dữ liệu công ty cũ chưa có status.
  const statusCondition =
    input.status === "suspended"
      ? { $ne: "suspended" as const }
      : "suspended" as const;

  const updated = await Company.findOneAndUpdate(
    {
      _id: companyId,
      status: statusCondition,
    },
    {
      $set: {
        status: input.status,
        moderationReason:
          input.status === "suspended"
            ? input.reason ?? ""
            : "",
        moderatedAt: new Date(),
        moderatedBy: new Types.ObjectId(adminId),
      },
    },
    {
      returnDocument: "after",
      runValidators: true,
    }
  );

  if (!updated) {
    throw new AdminModerationError(
      409,
      "Trạng thái công ty vừa thay đổi"
    );
  }

  return formatCompany(updated);
};

// ======================================
// PHẦN B. KIỂM DUYỆT TIN TUYỂN DỤNG
// ======================================

// 4. Danh sách tất cả tin tuyển dụng
export const listAdminJobs = async (
  input: AdminJobQuery
) => {
  const filter = {
    ...(input.status
      ? { status: input.status }
      : {}),

    ...(input.companyId
      ? {
          companyId: new Types.ObjectId(
            input.companyId
          ),
        }
      : {}),

    ...(input.keyword
      ? {
          title: new RegExp(
            escapeRegex(input.keyword),
            "i"
          ),
        }
      : {}),
  };

  const [jobs, total] = await Promise.all([
    Job.find(filter)
      .sort({ _id: -1 })
      .skip((input.page - 1) * input.limit)
      .limit(input.limit),

    Job.countDocuments(filter),
  ]);

  const companies = await Company.find({
    _id: {
      $in: jobs.map((job) => job.companyId),
    },
  }).select("name status");

  const companyMap = new Map(
    companies.map((company) => [
      String(company._id),
      {
        name: company.name,
        status: company.status ?? "active",
      },
    ])
  );

  return {
    jobs: jobs.map((job) => ({
      ...formatJob(job),
      company:
        companyMap.get(String(job.companyId)) ??
        null,
    })),
    pagination: paginationResult(
      input.page,
      input.limit,
      total
    ),
  };
};

// 5. Chi tiết tin tuyển dụng
export const getAdminJob = async (
  jobId: string
) => {
  const job = await Job.findById(jobId);

  if (!job) {
    throw new AdminModerationError(
      404,
      "Không tìm thấy tin tuyển dụng"
    );
  }

  const [company, category] = await Promise.all([
    Company.findById(job.companyId)
      .select("name status"),
    JobCategory.findById(job.categoryId)
      .select("name slug isActive"),
  ]);

  return {
    ...formatJob(job),
    company: company
      ? {
          id: String(company._id),
          name: company.name,
          status: company.status ?? "active",
        }
      : null,
    category: category
      ? formatCategory(category)
      : null,
  };
};

// 6. Admin đóng tin tuyển dụng
export const closeJobByAdmin = async (
  adminId: string,
  jobId: string,
  input: CloseJobInput
) => {
  const updated = await Job.findOneAndUpdate(
    {
      _id: jobId,
      status: "published",
    },
    {
      $set: {
        status: "closed",
        closedByAdminReason: input.reason,
        closedByAdminAt: new Date(),
        closedByAdminId: new Types.ObjectId(adminId),
      },
    },
    {
      returnDocument: "after",
      runValidators: true,
    }
  );

  if (!updated) {
    const exists = await Job.exists({ _id: jobId });

    throw new AdminModerationError(
      exists ? 409 : 404,
      exists
        ? "Chỉ có thể đóng tin đang xuất bản"
        : "Không tìm thấy tin tuyển dụng"
    );
  }

  return formatJob(updated);
};

// ======================================
// PHẦN C. QUẢN LÝ DANH MỤC
// ======================================

// 7. Xem các danh mục
export const listAdminCategories = async (
  input: AdminCategoryQuery
) => {
  const filter =
    input.isActive === undefined
      ? {}
      : {
          isActive: input.isActive === "true",
        };

  const categories = await JobCategory.find(filter)
    .sort({ name: 1 });

  return {
    categories: categories.map(formatCategory),
  };
};

// 8. Tạo danh mục mới
export const createAdminCategory = async (
  input: CreateAdminCategoryInput
) => {
  try {
    const category = await JobCategory.create({
      name: input.name,
      slug: input.slug,
      isActive: true,
    });

    return formatCategory(category);
  } catch (error) {
    if (isDuplicateKey(error)) {
      throw new AdminModerationError(
        409,
        "Slug danh mục đã tồn tại"
      );
    }

    throw error;
  }
};

// 9. Sửa hoặc vô hiệu hóa danh mục
export const updateAdminCategory = async (
  categoryId: string,
  input: UpdateAdminCategoryInput
) => {
  const category = await JobCategory.findById(
    categoryId
  );

  if (!category) {
    throw new AdminModerationError(
      404,
      "Không tìm thấy danh mục"
    );
  }

  // Không ngừng sử dụng một danh mục đang có
  // tin tuyển dụng công khai còn hạn.
  if (
    input.isActive === false &&
    category.isActive
  ) {
    const hasPublishedJobs = await Job.exists({
      categoryId: category._id,
      status: "published",
      applicationDeadline: {
        $gt: new Date(),
      },
    });

    if (hasPublishedJobs) {
      throw new AdminModerationError(
        409,
        "Danh mục còn tin tuyển dụng đang hoạt động"
      );
    }
  }

  try {
    const updated = await JobCategory.findOneAndUpdate(
      {
        _id: categoryId,
        ...(input.isActive === false
          ? { isActive: true }
          : {}),
      },
      {
        $set: input,
      },
      {
        returnDocument: "after",
        runValidators: true,
      }
    );

    if (!updated) {
      throw new AdminModerationError(
        409,
        "Danh mục vừa được thay đổi"
      );
    }

    return formatCategory(updated);
  } catch (error) {
    if (isDuplicateKey(error)) {
      throw new AdminModerationError(
        409,
        "Slug danh mục đã tồn tại"
      );
    }

    throw error;
  }
};

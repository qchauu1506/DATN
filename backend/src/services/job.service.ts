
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
// FORMAT JOB
// ======================================

const formatJob = (
  job: HydratedDocument<IJob>
) => ({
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

  isExpired:
    job.applicationDeadline <= new Date(),

  status: job.status,
  publishedAt: job.publishedAt,
  createdAt: job.createdAt,
  updatedAt: job.updatedAt,
});

// ======================================
// KIỂM TRA DANH MỤC
// ======================================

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

// ======================================
// CHỐNG KÝ TỰ ĐẶC BIỆT TRONG REGEX
// ======================================

const escapeRegex = (value: string): string =>
  value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

// ======================================
// PHÂN TRANG
// ======================================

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
// BỔ SUNG: XÂY DỰNG BỘ LỌC LƯƠNG
// ======================================

const applySalaryFilters = (
  filter: QueryFilter<IJob>,
  input: SearchJobsInput
): void => {
  const {
    minSalary,
    maxSalary,
    salaryType,
    includeNegotiable,
  } = input;

  const hasRange =
    minSalary !== undefined ||
    maxSalary !== undefined;

  // Tin có mức lương công bố thực tế.
  const disclosedFilter: QueryFilter<IJob> = {
    salaryNegotiable: { $ne: true },

    $or: [
      {
        salaryMin: {
          $gte: 0,
        },
      },
      {
        salaryMax: {
          $gte: 0,
        },
      },
    ],
  };

  // Tin lương thỏa thuận.
  const negotiableFilter: QueryFilter<IJob> = {
    salaryNegotiable: true,
  };

  // Chỉ lấy tin lương thỏa thuận.
  if (salaryType === "negotiable") {
    filter.$and = [
      ...(filter.$and ?? []),
      negotiableFilter,
    ];

    return;
  }

  // Không chọn khoảng lương.
  if (!hasRange) {
    if (salaryType === "disclosed") {
      filter.$and = [
        ...(filter.$and ?? []),
        disclosedFilter,
      ];
    }

    return;
  }

  // Có chọn khoảng lương.
  const salaryConditions: QueryFilter<IJob>[] = [
    disclosedFilter,
  ];

  // Khoảng lương của tin phải giao với
  // khoảng lương mà ứng viên mong muốn.
  //
  // Ví dụ:
  // Tin 15–25 triệu.
  // Ứng viên lọc 20–30 triệu.
  // Tin này vẫn phù hợp.

  if (minSalary !== undefined) {
    salaryConditions.push({
      $or: [
        {
          salaryMax: {
            $gte: minSalary,
          },
        },

        // Nếu chỉ có salaryMin,
        // dùng mức duy nhất được công bố.
        {
          salaryMax: null,
          salaryMin: {
            $gte: minSalary,
          },
        },
      ],
    });
  }

  if (maxSalary !== undefined) {
    salaryConditions.push({
      $or: [
        {
          salaryMin: {
            $lte: maxSalary,
          },
        },

        // Nếu chỉ có salaryMax,
        // dùng mức duy nhất được công bố.
        {
          salaryMin: null,
          salaryMax: {
            $lte: maxSalary,
          },
        },
      ],
    });
  }

  const rangeFilter: QueryFilter<IJob> = {
    $and: salaryConditions,
  };

  // Có thể mở rộng kết quả để bao gồm
  // tin lương thỏa thuận nếu được chọn.
  if (
    includeNegotiable &&
    salaryType === "all"
  ) {
    filter.$and = [
      ...(filter.$and ?? []),

      {
        $or: [
          rangeFilter,
          negotiableFilter,
        ],
      },
    ];

    return;
  }

  filter.$and = [
    ...(filter.$and ?? []),
    rangeFilter,
  ];
};

// ======================================
// BỔ SUNG: SẮP XẾP DANH SÁCH TIN
// ======================================

const getSortedPublicJobs = async (
  filter: QueryFilter<IJob>,
  input: SearchJobsInput
): Promise<HydratedDocument<IJob>[]> => {
  const { page, limit, sort } = input;

  const skip = (page - 1) * limit;

  // Sắp xếp theo hạn ứng tuyển.
  if (sort === "deadline") {
    return Job.find(filter)
      .sort({
        applicationDeadline: 1,
        _id: 1,
      })
      .skip(skip)
      .limit(limit)
      .exec();
  }

  // Giữ cách sắp xếp cũ cho tin mới nhất.
  if (
    sort !== "salary_desc" &&
    sort !== "salary_asc"
  ) {
    return Job.find(filter)
      .sort({
        publishedAt: -1,
        _id: -1,
      })
      .skip(skip)
      .limit(limit)
      .exec();
  }

  const direction: 1 | -1 =
    sort === "salary_desc" ? -1 : 1;

  // Sắp xếp lương trên toàn bộ dữ liệu MongoDB
  // trước khi phân trang.
  //
  // Ưu tiên salaryMin.
  // Nếu không có salaryMin thì dùng salaryMax.
  //
  // Tin lương thỏa thuận hoặc chưa công bố
  // mức lương luôn được đưa xuống cuối.

  const knownSalary = {
    $and: [
      {
        $ne: [
          "$salaryNegotiable",
          true,
        ],
      },

      {
        $or: [
          { $isNumber: "$salaryMin" },
          { $isNumber: "$salaryMax" },
        ],
      },
    ],
  };

  const orderedIds = await Job.aggregate<{
    _id: Types.ObjectId;
  }>([
    {
      $match: filter,
    },

    {
      $addFields: {
        _salaryKnown: {
          $cond: [
            knownSalary,
            1,
            0,
          ],
        },

        _salaryRank: {
          $cond: [
            knownSalary,

            {
              $ifNull: [
                "$salaryMin",
                "$salaryMax",
              ],
            },

            null,
          ],
        },
      },
    },

    {
      $sort: {
        _salaryKnown: -1,
        _salaryRank: direction,
        publishedAt: -1,
        _id: -1,
      },
    },

    {
      $skip: skip,
    },

    {
      $limit: limit,
    },

    {
      $project: {
        _id: 1,
      },
    },
  ]);

  if (orderedIds.length === 0) {
    return [];
  }

  const ids = orderedIds.map(
    (item) => item._id
  );

  // Lấy lại document Mongoose để tương thích
  // với formatJob() và các kiểu dữ liệu cũ.
  const jobs = await Job.find({
    ...filter,

    _id: {
      $in: ids,
    },
  }).exec();

  const jobMap = new Map(
    jobs.map((job) => [
      String(job._id),
      job,
    ])
  );

  // Giữ đúng thứ tự do aggregation trả về.
  const orderedJobs: HydratedDocument<IJob>[] =
    [];

  for (const id of ids) {
    const job = jobMap.get(String(id));

    if (job) {
      orderedJobs.push(job);
    }
  }

  return orderedJobs;
};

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

  // Công ty bị khóa không được tạo tin mới.
  if (company.status === "suspended") {
    throw new JobError(
      403,
      "Công ty đang bị tạm khóa, không thể đăng tin tuyển dụng"
    );
  }

  await ensureActiveCategory(
    input.categoryId
  );

  const job = await Job.create({
    ...input,

    recruiterId:
      new Types.ObjectId(recruiterId),

    companyId: company._id,

    categoryId:
      new Types.ObjectId(input.categoryId),

    benefits: input.benefits ?? "",

    salaryMin: input.salaryMin ?? null,

    salaryMax: input.salaryMax ?? null,

    salaryNegotiable:
      input.salaryNegotiable ?? false,

    hiringCount: input.hiringCount ?? 1,

    applicationDeadline:
      new Date(input.applicationDeadline),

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

  const filter = {
    recruiterId,
  };

  const [jobs, total] = await Promise.all([
    Job.find(filter)
      .sort({ createdAt: -1 })
      .skip((page - 1) * limit)
      .limit(limit),

    Job.countDocuments(filter),
  ]);

  return {
    jobs: jobs.map(formatJob),

    pagination: getPagination(
      page,
      limit,
      total
    ),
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
    throw new JobError(
      404,
      "Không tìm thấy tin tuyển dụng"
    );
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
    throw new JobError(
      404,
      "Không tìm thấy tin tuyển dụng"
    );
  }

  // Giữ nguyên quy tắc kiểm duyệt cũ.
  // Tin đã đóng được sửa để tuyển lại.
  // Tin bị Admin gỡ không được sửa.
  if (
    await AdminRemovedJob.exists({
      jobId: job._id,
    })
  ) {
    throw new JobError(
      403,
      "Tin đã bị Admin gỡ vì vi phạm, không được chỉnh sửa hoặc đăng lại"
    );
  }

  const combined = {
    title: input.title ?? job.title,

    categoryId:
      input.categoryId ??
      String(job.categoryId),

    description:
      input.description ??
      job.description,

    requirements:
      input.requirements ??
      job.requirements,

    benefits:
      input.benefits ??
      job.benefits,

    location:
      input.location ??
      job.location,

    workplaceType:
      input.workplaceType ??
      job.workplaceType,

    employmentType:
      input.employmentType ??
      job.employmentType,

    experienceLevel:
      input.experienceLevel ??
      job.experienceLevel,

    salaryMin:
      input.salaryMin === undefined
        ? job.salaryMin
        : input.salaryMin,

    salaryMax:
      input.salaryMax === undefined
        ? job.salaryMax
        : input.salaryMax,

    salaryNegotiable:
      input.salaryNegotiable ??
      job.salaryNegotiable,

    hiringCount:
      input.hiringCount ??
      job.hiringCount,

    applicationDeadline:
      input.applicationDeadline ??
      job.applicationDeadline.toISOString(),
  };

  const validation =
    createJobSchema.safeParse(combined);

  if (!validation.success) {
    throw new JobError(
      400,

      validation.error.issues[0]?.message ??
      "Dữ liệu cập nhật không hợp lệ"
    );
  }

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
    await ensureActiveCategory(
      input.categoryId
    );
  }

  const updateData: Record<string, unknown> =
  {
    ...input,
  };

  if (input.categoryId !== undefined) {
    updateData.categoryId =
      new Types.ObjectId(input.categoryId);
  }

  if (
    input.applicationDeadline !== undefined
  ) {
    updateData.applicationDeadline =
      newDeadline;
  }

  const updatedJob =
    await Job.findOneAndUpdate(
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
// 5. XUẤT BẢN / ĐĂNG LẠI TIN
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
    throw new JobError(
      404,
      "Không tìm thấy tin tuyển dụng"
    );
  }

  if (
    job.status !== "draft" &&
    job.status !== "closed"
  ) {
    throw new JobError(
      409,
      "Chỉ có thể đăng tin nháp hoặc đăng lại tin đã đóng"
    );
  }

  // Không cho đăng lại tin bị Admin gỡ.
  if (
    await AdminRemovedJob.exists({
      jobId: job._id,
    })
  ) {
    throw new JobError(
      403,
      "Tin đã bị Admin gỡ vì vi phạm, không thể đăng lại"
    );
  }

  // Kiểm tra lại nội dung trước khi xuất bản.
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

    applicationDeadline:
      job.applicationDeadline.toISOString(),
  });

  if (!validation.success) {
    const issue = validation.error.issues[0];

    throw new JobError(
      400,

      `Tin chưa đủ điều kiện đăng: ${issue?.path.join(".") || "dữ liệu"
      } - ${issue?.message || "không hợp lệ"
      }`
    );
  }

  const activeCompany = await Company.exists({
    _id: job.companyId,

    recruiterId,

    status: {
      $ne: "suspended",
    },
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

  const updatedJob =
    await Job.findOneAndUpdate(
      {
        _id: jobId,

        recruiterId,

        // Chống thay đổi trạng thái đồng thời.
        status: job.status,

        applicationDeadline: {
          $gt: now,
        },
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
    throw new JobError(
      404,
      "Không tìm thấy tin tuyển dụng"
    );
  }

  if (job.status !== "published") {
    throw new JobError(
      409,
      "Chỉ có thể đóng tin đã xuất bản"
    );
  }

  const updatedJob =
    await Job.findOneAndUpdate(
      {
        _id: jobId,

        recruiterId,

        status: "published",
      },

      {
        $set: {
          status: "closed",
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
    throw new JobError(
      404,
      "Không tìm thấy tin tuyển dụng"
    );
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

  return {
    deleted: true,
  };
};

// ======================================
// 8. TÌM KIẾM TIN CÔNG KHAI
// BỔ SUNG LỌC LƯƠNG VÀ SẮP XẾP
// ======================================

export const searchPublicJobs = async (
  input: SearchJobsInput
) => {
  const { page, limit } = input;

  // Chỉ công khai tin còn hạn
  // và thuộc công ty chưa bị khóa.
  const activeCompanyIds =
    (await Company.distinct("_id", {
      status: {
        $ne: "suspended",
      },
    })) as Types.ObjectId[];

  const filter: QueryFilter<IJob> = {
    status: "published",

    applicationDeadline: {
      $gt: new Date(),
    },

    companyId: {
      $in: activeCompanyIds,
    },
  };

  // ====================================
  // GIỮ NGUYÊN CÁC BỘ LỌC CŨ
  // ====================================

  if (input.categoryId) {
    filter.categoryId =
      new Types.ObjectId(input.categoryId);
  }

  if (input.employmentType) {
    filter.employmentType =
      input.employmentType;
  }

  if (input.workplaceType) {
    filter.workplaceType =
      input.workplaceType;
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

  // ====================================
  // BỘ LỌC MỨC LƯƠNG MỚI
  // ====================================

  applySalaryFilters(
    filter,
    input
  );

  // ====================================
  // SẮP XẾP VÀ PHÂN TRANG
  // ====================================

  const [jobs, total] = await Promise.all([
    getSortedPublicJobs(
      filter,
      input
    ),

    Job.countDocuments(filter),
  ]);

  // ====================================
  // THÔNG TIN CÔNG TY
  // ====================================

  const companies = await Company.find({
    _id: {
      $in: jobs.map(
        (job) => job.companyId
      ),
    },
  }).select(
    "name logoUrl industry"
  );

  const companyMap = new Map(
    companies.map((company) => [
      String(company._id),

      {
        name: company.name,

        logoUrl:
          company.logoUrl ?? null,

        industry: company.industry,
      },
    ])
  );

  return {
    jobs: jobs.map((job) => ({
      ...formatJob(job),

      company:
        companyMap.get(
          String(job.companyId)
        ) ?? null,
    })),

    pagination: getPagination(
      page,
      limit,
      total
    ),
  };
};

// ======================================
// 9. CHI TIẾT TIN CÔNG KHAI
// ======================================

export const getPublicJob = async (
  jobId: string
) => {
  const job = await Job.findOne({
    _id: jobId,

    status: "published",

    applicationDeadline: {
      $gt: new Date(),
    },
  });

  if (!job) {
    throw new JobError(
      404,
      "Tin tuyển dụng không tồn tại hoặc không còn hiển thị"
    );
  }

  const [company, category] =
    await Promise.all([
      Company.findById(job.companyId),

      JobCategory.findById(job.categoryId),
    ]);

  if (
    !company ||
    company.status === "suspended"
  ) {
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

      logoUrl:
        company.logoUrl ?? null,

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

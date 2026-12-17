import { Types } from "mongoose";

import {
  Job,
  type IJob,
} from "../../models/job.model";

import {
  Company,
} from "../../models/company.model";

import {
  JobApplication,
  type IApplication,
} from "../../models/application.model";

import type {
  QueryFilter,
} from "mongoose";

import type {
  ChatIntent,
} from "../../validators/ai_chat.validator";

import { AIError } from "./ai_error";

// ======================================
// 1. TYPES
// ======================================

export type ChatUserRole =
  "candidate" | "recruiter";

export interface ChatUserContext {
  userId: string;
  role: ChatUserRole;
}

const SEARCH_LIMIT = 10;
const HISTORY_LIMIT = 20;

// ======================================
// 2. COMMON HELPERS
// ======================================

const escapeRegex = (
  value: string
): string => {
  return value.replace(
    /[.*+?^${}()|[\]\\]/g,
    "\\$&"
  );
};

const requireUserId = (
  userId: string
): Types.ObjectId => {
  if (!/^[a-fA-F0-9]{24}$/.test(userId)) {
    throw new AIError(
      400,
      "ID người dùng không hợp lệ"
    );
  }

  return new Types.ObjectId(userId);
};

const requireRole = (
  actualRole: ChatUserRole,
  expectedRole: ChatUserRole
): void => {
  if (actualRole !== expectedRole) {
    throw new AIError(
      403,
      "Bạn không có quyền truy cập nội dung này"
    );
  }
};

const buildKeywordFilter = (
  keyword: string
) => ({
  $regex: escapeRegex(keyword.trim()),
  $options: "i",
});

// ======================================
// 3. SEARCH PUBLIC JOBS
// ======================================

const searchJobs = async (
  keyword: string,
  location: string
) => {
  const activeCompanies = await Company.find({
  status: {
    $ne: "suspended",
  },
})
  .select("_id")
  .lean();

const activeCompanyIds = activeCompanies.map(
  (company) => company._id
);

  const filter: QueryFilter<IJob> = {
    status: "published",

    applicationDeadline: {
      $gt: new Date(),
    },

    companyId: {
      $in: activeCompanyIds,
    },
  };

  if (keyword.trim()) {
    filter.title =
      buildKeywordFilter(keyword);
  }

  if (location.trim()) {
    filter.location =
      buildKeywordFilter(location);
  }

  const [jobs, total] =
    await Promise.all([
      Job.find(filter)
        .select(
          "_id companyId title location " +
          "salaryMin salaryMax salaryNegotiable " +
          "employmentType workplaceType " +
          "experienceLevel applicationDeadline"
        )
        .sort({
          publishedAt: -1,
        })
        .limit(SEARCH_LIMIT)
        .lean(),

      Job.countDocuments(filter),
    ]);

  const companies = await Company.find({
    _id: {
      $in: jobs.map(
        (job) => job.companyId
      ),
    },
  })
    .select("_id name")
    .lean();

  const companyMap = new Map(
    companies.map((company) => [
      String(company._id),
      company.name,
    ])
  );

  return {
    type: "search_jobs",

    total,

    returnedCount: jobs.length,

    truncated: total > jobs.length,

    filters: {
      keyword,
      location,
    },

    jobs: jobs.map((job) => ({
      jobId: String(job._id),

      title: job.title,

      companyName:
        companyMap.get(
          String(job.companyId)
        ) ?? null,

      location: job.location,

      salaryMin: job.salaryMin,

      salaryMax: job.salaryMax,

      salaryNegotiable:
        job.salaryNegotiable,

      employmentType:
        job.employmentType,

      workplaceType:
        job.workplaceType,

      experienceLevel:
        job.experienceLevel,

      applicationDeadline:
        job.applicationDeadline,
    })),
  };
};

// ======================================
// 4. CANDIDATE APPLICATIONS
// ======================================

const getMyApplications = async (
  user: ChatUserContext,
  keyword: string
) => {
  requireRole(user.role, "candidate");

  const candidateId =
    requireUserId(user.userId);

  const filter = {
    candidateId,

    ...(keyword.trim()
      ? {
          jobTitleSnapshot:
            buildKeywordFilter(keyword),
        }
      : {}),
  };

  const [applications, total] =
    await Promise.all([
      JobApplication.find(filter)
        .select(
          "_id jobId jobTitleSnapshot " +
          "companyNameSnapshot status " +
          "createdAt statusUpdatedAt"
        )
        .sort({
          createdAt: -1,
        })
        .limit(HISTORY_LIMIT)
        .lean(),

      JobApplication.countDocuments(
        filter
      ),
    ]);

  return {
    type: "my_applications",

    total,

    returnedCount:
      applications.length,

    truncated:
      total > applications.length,

    applications: applications.map(
      (application) => ({
        applicationId:
          String(application._id),

        jobId:
          String(application.jobId),

        jobTitle:
          application.jobTitleSnapshot,

        companyName:
          application.companyNameSnapshot,

        status: application.status,

        appliedAt:
          application.createdAt,

        statusUpdatedAt:
          application.statusUpdatedAt,
      })
    ),
  };
};

// ======================================
// 5. CANDIDATE INTERVIEWS
// ======================================

const getMyInterviews = async (
  user: ChatUserContext,
  keyword: string
) => {
  requireRole(user.role, "candidate");

  const candidateId =
    requireUserId(user.userId);

  const filter: QueryFilter<IApplication> = {
  candidateId,

  status: {
    $ne: "withdrawn",
  },

  "interview.scheduledAt": {
    $exists: true,
  },

  ...(keyword.trim()
    ? {
        jobTitleSnapshot:
          buildKeywordFilter(keyword),
      }
    : {}),
};

  const [applications, total] =
    await Promise.all([
      JobApplication.find(filter)
        .select(
          "_id jobId jobTitleSnapshot " +
          "companyNameSnapshot " +
          "interview.scheduledAt " +
          "interview.durationMinutes " +
          "interview.mode interview.status"
        )
        .sort({
          "interview.scheduledAt": -1,
        })
        .limit(HISTORY_LIMIT)
        .lean(),

      JobApplication.countDocuments(
        filter
      ),
    ]);

  return {
    type: "my_interviews",

    total,

    returnedCount:
      applications.length,

    truncated:
      total > applications.length,

    interviews: applications.map(
      (application) => ({
        applicationId:
          String(application._id),

        jobTitle:
          application.jobTitleSnapshot,

        companyName:
          application.companyNameSnapshot,

        scheduledAt:
          application.interview
            ?.scheduledAt,

        durationMinutes:
          application.interview
            ?.durationMinutes,

        mode:
          application.interview?.mode,

        status:
          application.interview?.status,
      })
    ),
  };
};

// ======================================
// 6. RECRUITER JOBS
// ======================================

const getMyJobs = async (
  user: ChatUserContext,
  keyword: string
) => {
  requireRole(user.role, "recruiter");

  const recruiterId =
    requireUserId(user.userId);

  const filter = {
    recruiterId,

    ...(keyword.trim()
      ? {
          title:
            buildKeywordFilter(keyword),
        }
      : {}),
  };

  const [jobs, total] =
    await Promise.all([
      Job.find(filter)
        .select(
          "_id title location status " +
          "hiringCount applicationDeadline " +
          "createdAt"
        )
        .sort({
          createdAt: -1,
        })
        .limit(HISTORY_LIMIT)
        .lean(),

      Job.countDocuments(filter),
    ]);

  return {
    type: "my_jobs",

    total,

    returnedCount: jobs.length,

    truncated: total > jobs.length,

    jobs: jobs.map((job) => ({
      jobId: String(job._id),

      title: job.title,

      location: job.location,

      status: job.status,

      hiringCount: job.hiringCount,

      applicationDeadline:
        job.applicationDeadline,

      expired:
        job.applicationDeadline <=
        new Date(),

      createdAt: job.createdAt,
    })),
  };
};

// ======================================
// 7. RECRUITMENT STATISTICS
// ======================================

const getRecruitmentStatistics =
  async (
    user: ChatUserContext,
    keyword: string
  ) => {
    requireRole(user.role, "recruiter");

    const recruiterId =
      requireUserId(user.userId);

    const filter = {
      recruiterId,

      ...(keyword.trim()
        ? {
            title:
              buildKeywordFilter(keyword),
          }
        : {}),
    };

    const jobs = await Job.find(filter)
      .select("_id title")
      .lean();

    const jobIds = jobs.map(
      (job) => job._id
    );

    const statusCounts = {
      submitted: 0,
      reviewing: 0,
      shortlisted: 0,
      interviewing: 0,
      hired: 0,
      rejected: 0,
      withdrawn: 0,
    };

    if (jobIds.length === 0) {
      return {
        type: "recruitment_statistics",
        totalJobs: 0,
        totalApplications: 0,
        statusCounts,
        jobs: [],
      };
    }

    const grouped =
      await JobApplication.aggregate<{
        _id: {
          jobId: Types.ObjectId;
          status: string;
        };
        count: number;
      }>([
        {
          $match: {
            jobId: {
              $in: jobIds,
            },
          },
        },

        {
          $group: {
            _id: {
              jobId: "$jobId",
              status: "$status",
            },

            count: {
              $sum: 1,
            },
          },
        },
      ]);

    const countByJob =
      new Map<string, number>();

    let totalApplications = 0;

    for (const item of grouped) {
      const jobId =
        String(item._id.jobId);

      const status =
        item._id.status as
          keyof typeof statusCounts;

      if (
        Object.prototype.hasOwnProperty.call(
          statusCounts,
          status
        )
      ) {
        statusCounts[status] +=
          item.count;
      }

      totalApplications += item.count;

      countByJob.set(
        jobId,
        (countByJob.get(jobId) ?? 0) +
          item.count
      );
    }

    const jobStatistics = jobs
      .map((job) => ({
        jobId: String(job._id),

        title: job.title,

        totalApplications:
          countByJob.get(
            String(job._id)
          ) ?? 0,
      }))
      .sort(
        (a, b) =>
          b.totalApplications -
          a.totalApplications
      );

    return {
      type: "recruitment_statistics",

      totalJobs: jobs.length,

      totalApplications,

      statusCounts,

      returnedJobCount: Math.min(
        jobStatistics.length,
        HISTORY_LIMIT
      ),

      truncated:
        jobStatistics.length >
        HISTORY_LIMIT,

      jobs: jobStatistics.slice(
        0,
        HISTORY_LIMIT
      ),
    };
  };

// ======================================
// 8. EXECUTE CHAT TOOL
// ======================================

export const executeChatTool = async (
  user: ChatUserContext,
  intent: ChatIntent
): Promise<unknown> => {
  requireUserId(user.userId);

  const keyword =
    intent.keyword.trim();

  const location =
    intent.location.trim();

  switch (intent.intent) {
    case "general":
      return {
        type: "general",
        data: null,
      };

    case "search_jobs":
      return searchJobs(
        keyword,
        location
      );

    case "my_applications":
      return getMyApplications(
        user,
        keyword
      );

    case "my_interviews":
      return getMyInterviews(
        user,
        keyword
      );

    case "my_jobs":
      return getMyJobs(
        user,
        keyword
      );

    case "recruitment_statistics":
      return getRecruitmentStatistics(
        user,
        keyword
      );

    default:
      throw new AIError(
        400,
        "Nội dung hỗ trợ không hợp lệ"
      );
  }
};
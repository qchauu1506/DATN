
import { User } from "../models/user.model";
import { Company } from "../models/company.model";
import { Job } from "../models/job.model";
import { JobApplication } from "../models/application.model";
import { Report } from "../models/report.model";

// ======================================
// KIỂU DỮ LIỆU THỐNG KÊ
// ======================================

type CountRow = {
  _id: string;
  count: number;
};

const getCount = (
  rows: CountRow[],
  key: string
): number => {
  return rows.find((row) => row._id === key)?.count ?? 0;
};

const getTotal = (rows: CountRow[]): number => {
  return rows.reduce(
    (sum, row) => sum + row.count,
    0
  );
};

// Tạo danh sách 6 tháng gần nhất,
// bao gồm tháng hiện tại, theo giờ Việt Nam.
const getLastSixMonths = (): string[] => {
  const now = new Date(
    Date.now() + 7 * 60 * 60 * 1000
  );

  const year = now.getUTCFullYear();
  const month = now.getUTCMonth();

  return Array.from({ length: 6 }, (_, index) => {
    const date = new Date(
      Date.UTC(year, month - 5 + index, 1)
    );

    return date.toISOString().slice(0, 7);
  });
};

// Thống kê số bản ghi được tạo theo tháng
const monthlyPipeline = (startDate: Date) => [
  {
    $match: {
      createdAt: { $gte: startDate },
    },
  },
  {
    $group: {
      _id: {
        $dateToString: {
          format: "%Y-%m",
          date: "$createdAt",
          timezone: "Asia/Ho_Chi_Minh",
        },
      },
      count: { $sum: 1 },
    },
  },
  {
    $sort: { _id: 1 as const },
  },
];

// ======================================
// DASHBOARD TỔNG QUAN
// ======================================

export const getAdminDashboard = async () => {
  const months = getLastSixMonths();

  const startDate = new Date(
    `${months[0]}-01T00:00:00+07:00`
  );

  const last30Days = new Date(
    Date.now() - 30 * 24 * 60 * 60 * 1000
  );

  const [
    userRoles,
    userStatuses,
    companyStatuses,
    jobStatuses,
    applicationStatuses,
    interviewStatuses,
    reportStatuses,
    newUsers,
    newApplications,
    monthlyUsers,
    monthlyApplications,
    visibleJobs,
  ] = await Promise.all([
    User.aggregate<CountRow>([
      {
        $group: {
          _id: "$role",
          count: { $sum: 1 },
        },
      },
    ]),

    User.aggregate<CountRow>([
      {
        $group: {
          _id: "$status",
          count: { $sum: 1 },
        },
      },
    ]),

    Company.aggregate<CountRow>([
      {
        $group: {
          _id: "$status",
          count: { $sum: 1 },
        },
      },
    ]),

    Job.aggregate<CountRow>([
      {
        $group: {
          _id: "$status",
          count: { $sum: 1 },
        },
      },
    ]),

    JobApplication.aggregate<CountRow>([
      {
        $group: {
          _id: "$status",
          count: { $sum: 1 },
        },
      },
    ]),

    JobApplication.aggregate<CountRow>([
      {
        $match: {
          "interview.status": { $exists: true },
        },
      },
      {
        $group: {
          _id: "$interview.status",
          count: { $sum: 1 },
        },
      },
    ]),

    Report.aggregate<CountRow>([
      {
        $group: {
          _id: "$status",
          count: { $sum: 1 },
        },
      },
    ]),

    User.countDocuments({
      createdAt: { $gte: last30Days },
    }),

    JobApplication.countDocuments({
      createdAt: { $gte: last30Days },
    }),

    User.aggregate<CountRow>(
      monthlyPipeline(startDate)
    ),

    JobApplication.aggregate<CountRow>(
      monthlyPipeline(startDate)
    ),

    // Chỉ đếm tin công khai còn hạn,
    // có công ty chưa bị khóa.
    Job.aggregate<{ count: number }>([
      {
        $match: {
          status: "published",
          applicationDeadline: {
            $gt: new Date(),
          },
        },
      },
      {
        $lookup: {
          from: Company.collection.name,
          localField: "companyId",
          foreignField: "_id",
          as: "company",
        },
      },
      {
        $match: {
          "company.0": { $exists: true },
          "company.status": {
            $ne: "suspended",
          },
        },
      },
      {
        $count: "count",
      },
    ]),
  ]);

  const companyTotal = getTotal(companyStatuses);
  const companySuspended = getCount(
    companyStatuses,
    "suspended"
  );

  return {
    accounts: {
      total: getTotal(userRoles),
      candidates: getCount(userRoles, "candidate"),
      recruiters: getCount(userRoles, "recruiter"),
      admins: getCount(userRoles, "admin"),
      suspended: getCount(
        userStatuses,
        "suspended"
      ),
      newLast30Days: newUsers,
    },

    companies: {
      total: companyTotal,
      active: companyTotal - companySuspended,
      suspended: companySuspended,
    },

    jobs: {
      total: getTotal(jobStatuses),
      draft: getCount(jobStatuses, "draft"),
      published: getCount(
        jobStatuses,
        "published"
      ),
      closed: getCount(jobStatuses, "closed"),
      visibleNow: visibleJobs[0]?.count ?? 0,
    },

    applications: {
      total: getTotal(applicationStatuses),
      submitted: getCount(
        applicationStatuses,
        "submitted"
      ),
      reviewing: getCount(
        applicationStatuses,
        "reviewing"
      ),
      shortlisted: getCount(
        applicationStatuses,
        "shortlisted"
      ),
      interviewing: getCount(
        applicationStatuses,
        "interviewing"
      ),
      hired: getCount(
        applicationStatuses,
        "hired"
      ),
      rejected: getCount(
        applicationStatuses,
        "rejected"
      ),
      withdrawn: getCount(
        applicationStatuses,
        "withdrawn"
      ),
      newLast30Days: newApplications,
    },

    interviews: {
      scheduled: getCount(
        interviewStatuses,
        "scheduled"
      ),
      completed: getCount(
        interviewStatuses,
        "completed"
      ),
      cancelled: getCount(
        interviewStatuses,
        "cancelled"
      ),
    },

    reports: {
      total: getTotal(reportStatuses),
      pending: getCount(reportStatuses, "pending"),
      reviewing: getCount(
        reportStatuses,
        "reviewing"
      ),
      resolved: getCount(
        reportStatuses,
        "resolved"
      ),
      dismissed: getCount(
        reportStatuses,
        "dismissed"
      ),
    },

    monthlyTrend: months.map((month) => ({
      month,
      newUsers: getCount(monthlyUsers, month),
      newApplications: getCount(
        monthlyApplications,
        month
      ),
    })),

    generatedAt: new Date(),
  };
};

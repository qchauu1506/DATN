import { Router, type Request, type Response } from "express";
import type { PipelineStage } from "mongoose";
import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { User } from "../models/user.model";
import { Job } from "../models/job.model";
import { Company } from "../models/company.model";
import { JobApplication } from "../models/application.model";
import { Report } from "../models/report.model";

const router = Router();
const timezone = "Asia/Ho_Chi_Minh";
const offset = 7 * 60 * 60 * 1000;
type CountRow = { _id: string | null; count: number };

function counts(rows: CountRow[]): Record<string, number> {
  return Object.fromEntries(rows.map((row) => [row._id ?? "unknown", row.count]));
}

function monthlyPipeline(start: Date, end: Date): PipelineStage[] {
  return [
    { $match: { createdAt: { $gte: start, $lt: end } } },
    { $group: {
      _id: { $dateToString: { format: "%Y-%m", date: "$createdAt", timezone } },
      count: { $sum: 1 },
    } },
  ];
}

router.get("/charts", authenticate, authorizeRoles("admin"), async (_req: Request, res: Response): Promise<void> => {
  try {
    const now = new Date();
    // Việt Nam UTC+7, dùng UTC getters để không phụ thuộc múi giờ máy chủ.
    const local = new Date(now.getTime() + offset);
    const year = local.getUTCFullYear();
    const month = local.getUTCMonth();
    const start = new Date(Date.UTC(year, month - 5, 1) - offset);
    const end = now;
    const keys = Array.from({ length: 6 }, (_, i) => {
      const d = new Date(Date.UTC(year, month - 5 + i, 1));
      return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
    });
    const [roles, jobs, reports, jobMonths, applicationMonths, totalCompanies, totalApplications] = await Promise.all([
      User.aggregate<CountRow>([{ $group: { _id: "$role", count: { $sum: 1 } } }]),
      Job.aggregate<CountRow>([{ $group: { _id: "$status", count: { $sum: 1 } } }]),
      Report.aggregate<CountRow>([{ $group: { _id: "$status", count: { $sum: 1 } } }]),
      Job.aggregate<CountRow>(monthlyPipeline(start, end)),
      JobApplication.aggregate<CountRow>(monthlyPipeline(start, end)),
      Company.countDocuments({}),
      JobApplication.countDocuments({}),
    ]);
    const accountsByRole = { candidate: 0, recruiter: 0, admin: 0, ...counts(roles) };
    const jobsByStatus = { draft: 0, published: 0, closed: 0, ...counts(jobs) };
    const reportsByStatus = { pending: 0, reviewing: 0, resolved: 0, dismissed: 0, ...counts(reports) };
    const sum = (group: Record<string, number>): number =>
      Object.values(group).reduce((total, value) => total + value, 0);
    const overview = {
      totalUsers: sum(accountsByRole),
      totalCandidates: accountsByRole.candidate,
      totalRecruiters: accountsByRole.recruiter,
      totalCompanies,
      totalJobs: sum(jobsByStatus),
      publishedJobs: jobsByStatus.published,
      totalApplications,
      totalReports: sum(reportsByStatus),
      pendingReports: reportsByStatus.pending,
    };
    const j = counts(jobMonths);
    const a = counts(applicationMonths);
    res.status(200).json({
      success: true,
      data: {
        timezone,
        generatedAt: now.toISOString(),
        overview,
        accountsByRole,
        jobsByStatus,
        reportsByStatus,
        months: keys.map((key) => ({ month: key, jobs: j[key] ?? 0, applications: a[key] ?? 0 })),
      },
    });
  } catch (error) {
    console.error("Admin dashboard charts:", error);
    res.status(500).json({ success: false, message: "Không tải được biểu đồ thống kê." });
  }
});

export default router;

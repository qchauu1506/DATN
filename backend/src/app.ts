import express from "express";
import cors from "cors";
import helmet from "helmet";
import morgan from "morgan";

import {
  loginLimiter,
  registerLimiter,
} from "./middlewares/security.middleware";

import {
  apiNotFound,
  apiErrorHandler,
} from "./middlewares/apiError.middleware";

import authRoutes from "./routes/auth.routes";
import accountRoutes from "./routes/account.routes";
import companyRoutes from "./routes/company.routes";
import jobCategoryRoutes from "./routes/jobCategory.routes";
import jobRoutes from "./routes/job.routes";
import candidateProfileRoutes from "./routes/candidateProfile.routes";
import cvRoutes from "./routes/cv.routes";
import applicationRoutes from "./routes/application.routes";
import recruiterApplicationRoutes from "./routes/recruiterApplication.routes";
import recruiterApplicantRoutes from "./routes/recruiterApplicant.routes";
import interviewRoutes from "./routes/interview.routes";
import adminUserRoutes from "./routes/adminUser.routes";
import adminModerationRoutes from "./routes/adminModeration.routes";
import adminDashboardRoutes from "./routes/adminDashboard.routes";

import {
  reportRoutes,
  adminReportRoutes,
} from "./routes/report.routes";

import interviewFeedbackRoutes from "./routes/interviewFeedback.routes";
import interviewTemplateRoutes from "./routes/interviewTemplate.routes";
import interviewInvitationRoutes from "./routes/interviewInvitation.routes";
import adminUserInsightsRoutes from "./routes/adminUserInsights.routes";
import recruiterCandidateAvatarRoutes from "./routes/recruiterCandidateAvatar.routes";
import adminUserActivityRoutes from "./routes/adminUserActivity.routes";
import adminModerationConsoleRoutes from "./routes/adminModerationConsole.routes";
import recruiterViolationReportRoutes from "./routes/recruiterViolationReport.routes";
import adminCategoryConsoleRoutes from "./routes/adminCategoryConsole.routes";

import aiRoutes from "./routes/ai.routes";

// BỔ SUNG MỚI: API hồ sơ và hình ảnh công ty
import companyMediaRoutes from "./routes/companyMedia.routes";
import adminDashboardChartsRoutes from "./routes/adminDashboardCharts.routes";
import savedJobRoutes from "./routes/savedJob.routes";

const app = express();

app.use(
  helmet({
    contentSecurityPolicy: false,
    crossOriginResourcePolicy: false,
    strictTransportSecurity:
      process.env.NODE_ENV === "production",
  })
);

app.use(cors());

app.use(
  express.json({
    limit: "100kb",
  })
);

app.use(morgan("dev"));

app.get("/api/health", (_req, res) => {
  res.status(200).json({
    success: true,
    message: "Recruitment API is running!",
    timestamp: new Date().toISOString(),
  });
});

app.post(
  "/api/auth/login",
  loginLimiter
);

app.post(
  "/api/auth/register",
  registerLimiter
);

app.use("/api/auth", authRoutes);

app.use("/api/account", accountRoutes);

app.use("/api/companies", companyRoutes);

// BỔ SUNG MỚI: Đăng ký API hồ sơ và hình ảnh công ty
app.use("/api/company-media", companyMediaRoutes);

app.use(
  "/api/job-categories",
  jobCategoryRoutes
);

app.use("/api/jobs", jobRoutes);

app.use(
  "/api/candidate-profiles",
  candidateProfileRoutes
);

app.use("/api/cvs", cvRoutes);

app.use(
  "/api/applications",
  applicationRoutes
);

app.use(
  "/api/recruiter/applications",
  recruiterApplicationRoutes
);

app.use(
  "/api/recruiter/applicant-management",
  recruiterApplicantRoutes
);

app.use(
  "/api/interviews",
  interviewRoutes
);

app.use("/api/admin", adminUserRoutes);

app.use(
  "/api/admin",
  adminModerationRoutes
);

app.use(
  "/api/admin",
  adminDashboardRoutes
);

app.use("/api/reports", reportRoutes);

app.use(
  "/api/admin",
  adminReportRoutes
);

app.use(
  "/api/interview-feedback",
  interviewFeedbackRoutes
);

app.use(
  "/api/recruiter/interview-templates",
  interviewTemplateRoutes
);

app.use(
  "/api/interview-invitations",
  interviewInvitationRoutes
);

app.use(
  "/api/admin/user-insights",
  adminUserInsightsRoutes
);

app.use(
  "/api/recruiter/candidate-avatars",
  recruiterCandidateAvatarRoutes
);

app.use(
  "/api/admin/user-activities",
  adminUserActivityRoutes
);

app.use(
  "/api/admin/moderation-console",
  adminModerationConsoleRoutes
);

app.use(
  "/api/recruiter/violation-reports",
  recruiterViolationReportRoutes
);

app.use(
  "/api/admin/category-console",
  adminCategoryConsoleRoutes
);
// API thống kê biểu đồ Admin
app.use(
  "/api/admin/dashboard",
  adminDashboardChartsRoutes
);
// Việc làm đã lưu của ứng viên
app.use("/api/saved-jobs", savedJobRoutes);

app.use("/api/ai", aiRoutes);

// Xử lý API không tồn tại
app.use("/api", apiNotFound);

// Xử lý lỗi toàn hệ thống
app.use(apiErrorHandler);

export default app;
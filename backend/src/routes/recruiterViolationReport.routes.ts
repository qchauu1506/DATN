import { Router } from "express";
import { Types, isValidObjectId, model } from "mongoose";

import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { Job } from "../models/job.model";
import { JobApplication } from "../models/application.model";
import { User } from "../models/user.model";
import "../models/report.model"; // Đăng ký model Report hiện có, không tạo collection mới.

const router = Router();
router.use(authenticate, authorizeRoles("recruiter"));

const allowedReasons = ["spam", "fraud", "misleading", "inappropriate", "other"] as const;

// Model đang có đã được import bằng side effect ở trên.
// report.model.ts phải được bổ sung targetType "candidate" như hướng dẫn.
const existingReportModel = () => model("Report");

function positiveInt(value: unknown, fallback: number, max: number) {
  const n = Number(value);
  return Number.isSafeInteger(n) && n > 0 ? Math.min(n, max) : fallback;
}

function reportData(row: Record<string, unknown>) {
  return {
    id: String(row._id ?? ""),
    targetType: String(row.targetType ?? ""),
    targetId: String(row.targetId ?? ""),
    reason: String(row.reason ?? ""),
    description: String(row.description ?? ""),
    status: String(row.status ?? "pending"),
    // Không lộ ghi chú nội bộ khi Admin chưa kết thúc xử lý.
    adminNote: ["resolved", "dismissed"].includes(String(row.status))
      ? String(row.adminNote ?? "") : "",
    createdAt: row.createdAt ?? null,
    updatedAt: row.updatedAt ?? null,
  };
}

// GET /api/recruiter/violation-reports/me?page=1&limit=10
router.get("/me", async (req, res) => {
  try {
    const reporterId = new Types.ObjectId(req.authUser!.id);
    const page = positiveInt(req.query.page, 1, 100000);
    const limit = positiveInt(req.query.limit, 10, 30);
    const Report = existingReportModel();

    const [items, total] = await Promise.all([
      Report.find({ reporterId }).sort({ createdAt: -1, _id: -1 })
        .skip((page - 1) * limit).limit(limit)
        .lean<Record<string, unknown>[]>().exec(),
      Report.countDocuments({ reporterId }).exec(),
    ]);

    res.json({
      success: true,
      data: {
        reports: items.map(reportData),
        pagination: { page, limit, total, totalPages: Math.ceil(total / limit) },
      },
    });
  } catch (error) {
    console.error("Recruiter my violation reports:", error);
    res.status(500).json({ success: false, message: "Không tải được báo cáo của bạn." });
  }
});

// POST /api/recruiter/violation-reports/candidate
// Body: { applicationId, reason, description }
// Recruiter chỉ được báo cáo Candidate đã nộp hồ sơ vào tin do chính mình quản lý.
router.post("/candidate", async (req, res) => {
  try {
    const applicationId: unknown = req.body?.applicationId;
    const reason: unknown = req.body?.reason;
    const description: unknown = req.body?.description;

    if (typeof applicationId !== "string" || !isValidObjectId(applicationId)) {
      res.status(400).json({ success: false, message: "Mã đơn ứng tuyển không hợp lệ." });
      return;
    }
    if (typeof reason !== "string" ||
      !allowedReasons.includes(reason as (typeof allowedReasons)[number])) {
      res.status(400).json({ success: false, message: "Lý do báo cáo không hợp lệ." });
      return;
    }
    if (typeof description !== "string" || description.trim().length < 12 ||
      description.trim().length > 1000) {
      res.status(400).json({ success: false, message: "Mô tả phải có từ 12 đến 1000 ký tự." });
      return;
    }

    const recruiterId = new Types.ObjectId(req.authUser!.id);
    const app = await JobApplication.findById(applicationId)
      .select("candidateId jobId")
      .lean<{ candidateId: Types.ObjectId; jobId: Types.ObjectId }>()
      .exec();
    if (!app) {
      res.status(404).json({ success: false, message: "Đơn ứng tuyển không tồn tại." });
      return;
    }

    const [ownsJob, candidate] = await Promise.all([
      Job.exists({ _id: app.jobId, recruiterId }),
      User.exists({ _id: app.candidateId, role: "candidate" }),
    ]);
    if (!ownsJob || !candidate) {
      // Không tiết lộ thông tin về ứng viên/đơn của doanh nghiệp khác.
      res.status(404).json({ success: false, message: "Không tìm thấy ứng viên thuộc tin bạn quản lý." });
      return;
    }

    const Report = existingReportModel();
    const reporterId = recruiterId;
    const targetId = app.candidateId;

    const duplicate = await Report.exists({ reporterId, targetType: "candidate", targetId });
    if (duplicate) {
      res.status(409).json({ success: false, message: "Bạn đã báo cáo ứng viên này trước đó." });
      return;
    }
    const oneDayAgo = new Date(Date.now() - 24 * 60 * 60 * 1000);
    const recentReports = await Report.countDocuments({
      reporterId, createdAt: { $gte: oneDayAgo },
    });
    if (recentReports >= 10) {
      res.status(429).json({ success: false, message: "Bạn đã gửi quá nhiều báo cáo trong 24 giờ." });
      return;
    }

    // Dùng chính model Report để báo cáo xuất hiện ở Admin > Báo cáo.
    const report = await Report.create({
      reporterId,
      targetType: "candidate",
      targetId,
      reason,
      description: description.trim(),
      status: "pending",
    });
    res.status(201).json({
      success: true,
      message: "Đã gửi báo cáo. Admin sẽ xem xét nội dung.",
      data: { report: { id: String(report._id), status: "pending" } },
    });
  } catch (error) {
    const err = error as { code?: number; name?: string; message?: string };
    if (err.code === 11000) {
      res.status(409).json({ success: false, message: "Bạn đã báo cáo ứng viên này trước đó." });
      return;
    }
    if (err.name === "ValidationError") {
      console.error("Report schema rejected candidate:", err.message);
      res.status(400).json({ success: false, message: "Model Report chưa cho phép báo cáo ứng viên. Cần thêm 'candidate' vào enum targetType." });
      return;
    }
    console.error("Recruiter create violation report:", error);
    res.status(500).json({ success: false, message: "Không gửi được báo cáo. Vui lòng thử lại." });
  }
});

export default router;

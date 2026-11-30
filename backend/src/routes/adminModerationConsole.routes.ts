import { Router } from "express";
import { Types, isValidObjectId, startSession } from "mongoose";

import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { Company } from "../models/company.model";
import { Job } from "../models/job.model";
import { User } from "../models/user.model";
import { AdminRemovedJob } from "../models/adminRemovedJob.model";

/**
 * Admin console endpoints isolated from the existing admin routes.
 * Mount BEFORE apiNotFound:
 *   app.use('/api/admin/moderation-console', adminModerationConsoleRoutes);
 * "Gỡ tin" đóng tin và ghi lại lịch sử kiểm duyệt; không xóa dữ liệu ứng tuyển.
 */
const router = Router();
router.use(authenticate, authorizeRoles("admin"));

function positiveInt(value: unknown, fallback: number, max: number): number {
  const parsed = Number(value);
  return Number.isSafeInteger(parsed) && parsed >= 1
    ? Math.min(parsed, max)
    : fallback;
}

function regexEscape(text: string): string {
  return text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

function queryText(value: unknown, max = 80): string {
  return typeof value === "string" ? value.trim().slice(0, max) : "";
}

function readableId(value: unknown): string {
  return value == null ? "" : String(value);
}

function toRecord(value: unknown): Record<string, unknown> {
  return value && typeof value === "object"
    ? (value as Record<string, unknown>)
    : {};
}

function companyResponse(raw: Record<string, unknown>) {
  const status = raw.status === "suspended" ? "suspended" : "active";
  return {
    id: readableId(raw._id),
    recruiterId: readableId(raw.recruiterId),
    name: raw.name ?? "",
    description: raw.description ?? "",
    industry: raw.industry ?? "",
    companySize: raw.companySize ?? raw.size ?? "",
    website: raw.website ?? "",
    email: raw.email ?? "",
    phone: raw.phone ?? "",
    address: raw.address ?? "",
    city: raw.city ?? "",
    location: raw.location ?? "",
    taxCode: raw.taxCode ?? "",
    status,
    createdAt: raw.createdAt ?? null,
    updatedAt: raw.updatedAt ?? null,
  };
}

function jobResponse(raw: Record<string, unknown>) {
  return {
    id: readableId(raw._id),
    companyId: readableId(raw.companyId),
    recruiterId: readableId(raw.recruiterId),
    categoryId: readableId(raw.categoryId),
    title: raw.title ?? "",
    description: raw.description ?? "",
    requirements: raw.requirements ?? "",
    benefits: raw.benefits ?? "",
    location: raw.location ?? "",
    workplaceType: raw.workplaceType ?? "",
    employmentType: raw.employmentType ?? "",
    salaryMin: raw.salaryMin ?? null,
    salaryMax: raw.salaryMax ?? null,
    salaryNegotiable: raw.salaryNegotiable ?? false,
    hiringCount: raw.hiringCount ?? null,
    status: raw.status ?? "draft",
    applicationDeadline: raw.applicationDeadline ?? null,
    publishedAt: raw.publishedAt ?? null,
    createdAt: raw.createdAt ?? null,
    updatedAt: raw.updatedAt ?? null,
  };
}

function pagination(page: number, limit: number, total: number) {
  return { page, limit, total, totalPages: Math.ceil(total / limit) };
}

const companyFields =
  "name description industry companySize size website email phone address city location taxCode " +
  "status recruiterId createdAt updatedAt";
const jobFields =
  "companyId recruiterId categoryId title description requirements benefits location " +
  "workplaceType employmentType salaryMin salaryMax salaryNegotiable hiringCount " +
  "status applicationDeadline publishedAt createdAt updatedAt";

// GET /api/admin/moderation-console/companies
router.get("/companies", async (req, res) => {
  try {
    const page = positiveInt(req.query.page, 1, 100000);
    const limit = positiveInt(req.query.limit, 10, 50);
    const keyword = queryText(req.query.keyword);
    const status = queryText(req.query.status, 16);
    if (status && !["active", "suspended"].includes(status)) {
      res.status(400).json({ success: false, message: "Trạng thái không hợp lệ." });
      return;
    }
    const filter: Record<string, unknown> = {};
    if (status === "active") filter.status = { $ne: "suspended" };
    if (status === "suspended") filter.status = "suspended";
    if (keyword) {
      const term = { $regex: regexEscape(keyword), $options: "i" };
      filter.$or = [{ name: term }, { email: term }, { industry: term }];
    }

    const [rawRows, total] = await Promise.all([
      Company.find(filter)
        .select(companyFields)
        .sort({ createdAt: -1, _id: -1 })
        .skip((page - 1) * limit)
        .limit(limit)
        .lean<Record<string, unknown>[]>()
        .exec(),
      Company.countDocuments(filter).exec(),
    ]);

    const rows = rawRows.map(companyResponse);
    const ids = rows.map((row) => new Types.ObjectId(row.id));
    const [jobCounts, recruiters] = await Promise.all([
      Job.aggregate<{ _id: Types.ObjectId; count: number }>([
        { $match: { companyId: { $in: ids } } },
        { $group: { _id: "$companyId", count: { $sum: 1 } } },
      ]),
      User.find({ _id: { $in: rows.map((row) => row.recruiterId).filter(isValidObjectId) } })
        .select("fullName email")
        .lean<Record<string, unknown>[]>()
        .exec(),
    ]);
    const jobMap = new Map(jobCounts.map((row) => [String(row._id), row.count]));
    const recruiterMap = new Map(recruiters.map((row) => [String(row._id), row]));
    res.json({
      success: true,
      data: {
        companies: rows.map((row) => ({
          ...row,
          jobCount: jobMap.get(row.id) ?? 0,
          recruiterName: recruiterMap.get(row.recruiterId)?.fullName ?? "",
          recruiterEmail: recruiterMap.get(row.recruiterId)?.email ?? "",
        })),
        pagination: pagination(page, limit, total),
      },
    });
  } catch (error) {
    console.error("Admin moderation companies:", error);
    res.status(500).json({ success: false, message: "Không tải được danh sách công ty." });
  }
});

// GET /api/admin/moderation-console/companies/:id
router.get("/companies/:id", async (req, res) => {
  try {
    const id = req.params.id;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "Mã công ty không hợp lệ." });
      return;
    }
    const company = await Company.findById(id)
      .select(companyFields)
      .lean<Record<string, unknown>>()
      .exec();
    if (!company) {
      res.status(404).json({ success: false, message: "Không tìm thấy công ty." });
      return;
    }
    const recruiterId = readableId(company.recruiterId);
    const [recruiter, jobs, publishedJobs] = await Promise.all([
      isValidObjectId(recruiterId)
        ? User.findById(recruiterId).select("fullName email status")
          .lean<Record<string, unknown>>().exec()
        : Promise.resolve(null),
      Job.countDocuments({ companyId: new Types.ObjectId(id) }),
      Job.countDocuments({ companyId: new Types.ObjectId(id), status: "published" }),
    ]);
    res.json({
      success: true,
      data: {
        company: companyResponse(company),
        recruiter: recruiter ? {
          fullName: recruiter.fullName ?? "",
          email: recruiter.email ?? "",
          status: recruiter.status ?? "",
        } : null,
        stats: { jobs, publishedJobs },
      },
    });
  } catch (error) {
    console.error("Admin company detail:", error);
    res.status(500).json({ success: false, message: "Không tải được thông tin công ty." });
  }
});

// PATCH /api/admin/moderation-console/companies/:id/status
router.patch("/companies/:id/status", async (req, res) => {
  try {
    const id = req.params.id;
    const next = req.body?.status;
    if (typeof id !== "string" || !isValidObjectId(id) ||
        (next !== "active" && next !== "suspended")) {
      res.status(400).json({ success: false, message: "Thông tin cập nhật không hợp lệ." });
      return;
    }
    const company = await Company.findById(id).select("status").lean<Record<string, unknown>>().exec();
    if (!company) {
      res.status(404).json({ success: false, message: "Công ty không tồn tại." });
      return;
    }
    const current = company.status === "suspended" ? "suspended" : "active";
    if (current === next) {
      res.status(409).json({ success: false, message: "Trạng thái công ty không thay đổi." });
      return;
    }
    // Tránh TypeScript suy luận bộ lọc thành union không tương thích
    // với overload của Mongoose.findOneAndUpdate().
    const updated = await Company.findOneAndUpdate(
      {
        _id: new Types.ObjectId(id),
        status: current === "suspended"
          ? "suspended"
          : { $ne: "suspended" },
      },
      { $set: { status: next } },
      { new: true, runValidators: true },
    ).select(companyFields).lean<Record<string, unknown>>().exec();
    if (!updated) {
      res.status(409).json({ success: false, message: "Trạng thái vừa thay đổi. Hãy tải lại." });
      return;
    }
    res.json({ success: true, message: next === "suspended" ? "Đã khóa công ty." : "Đã mở khóa công ty.", data: { company: companyResponse(updated) } });
  } catch (error) {
    console.error("Admin company status:", error);
    res.status(500).json({ success: false, message: "Không cập nhật được công ty." });
  }
});

// GET /api/admin/moderation-console/jobs
router.get("/jobs", async (req, res) => {
  try {
    const page = positiveInt(req.query.page, 1, 100000);
    const limit = positiveInt(req.query.limit, 10, 50);
    const keyword = queryText(req.query.keyword);
    const status = queryText(req.query.status, 16);
    if (status && !["draft", "published", "closed", "removed"].includes(status)) {
      res.status(400).json({ success: false, message: "Trạng thái tin không hợp lệ." });
      return;
    }
    const filter: Record<string, unknown> = {};
    if (status === "removed") {
      const removedIds = await AdminRemovedJob.distinct("jobId");
      filter._id = { $in: removedIds };
    } else if (status === "closed") {
      const removedIds = await AdminRemovedJob.distinct("jobId");
      filter.status = "closed";
      filter._id = { $nin: removedIds };
    } else if (status) {
      filter.status = status;
    }
    if (keyword) {
      const term = { $regex: regexEscape(keyword), $options: "i" };
      const matchingCompanyIds = await Company.distinct("_id", { name: term });
      filter.$or = [{ title: term }, { companyId: { $in: matchingCompanyIds } }];
    }
    const [rawRows, total] = await Promise.all([
      Job.find(filter)
        .select(jobFields)
        .sort({ createdAt: -1, _id: -1 })
        .skip((page - 1) * limit)
        .limit(limit)
        .lean<Record<string, unknown>[]>()
        .exec(),
      Job.countDocuments(filter).exec(),
    ]);
    const rows = rawRows.map(jobResponse);
    const removedRows = await AdminRemovedJob.find({
      jobId: { $in: rows.map((row) => row.id).filter(isValidObjectId) },
    }).select("jobId reason createdAt adminId previousStatus")
      .lean<Array<{ jobId: Types.ObjectId; reason: string; createdAt?: Date; adminId: Types.ObjectId; previousStatus: string }>>()
      .exec();
    const removedMap = new Map(removedRows.map((r) => [String(r.jobId), r]));
    const companies = await Company.find({
      _id: { $in: rows.map((row) => row.companyId).filter(isValidObjectId) },
    }).select("name status").lean<Record<string, unknown>[]>().exec();
    const companyMap = new Map(companies.map((row) => [String(row._id), row]));
    res.json({
      success: true,
      data: {
        jobs: rows.map((row) => ({
          ...row,
          status: removedMap.has(row.id) ? "removed" : row.status,
          removedAt: removedMap.get(row.id)?.createdAt ?? null,
          companyName: companyMap.get(row.companyId)?.name ?? "",
          companyStatus: companyMap.get(row.companyId)?.status === "suspended" ? "suspended" : "active",
        })),
        pagination: pagination(page, limit, total),
      },
    });
  } catch (error) {
    console.error("Admin moderation jobs:", error);
    res.status(500).json({ success: false, message: "Không tải được danh sách tin tuyển dụng." });
  }
});

// GET /api/admin/moderation-console/jobs/:id
router.get("/jobs/:id", async (req, res) => {
  try {
    const id = req.params.id;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "Mã tin không hợp lệ." });
      return;
    }
    const job = await Job.findById(id).select(jobFields).lean<Record<string, unknown>>().exec();
    if (!job) {
      res.status(404).json({ success: false, message: "Tin tuyển dụng không tồn tại." });
      return;
    }
    const companyId = readableId(job.companyId);
    const company = isValidObjectId(companyId)
      ? await Company.findById(companyId).select("name status")
          .lean<Record<string, unknown>>().exec()
      : null;
    const removal = await AdminRemovedJob.findOne({ jobId: new Types.ObjectId(id) })
      .select("reason createdAt adminId previousStatus")
      .lean<{ reason: string; createdAt?: Date; adminId: Types.ObjectId; previousStatus: string }>()
      .exec();
    res.json({
      success: true,
      data: {
        job: {
          ...jobResponse(job),
          status: removal ? "removed" : job.status,
          companyName: company?.name ?? "",
          companyStatus: company?.status === "suspended" ? "suspended" : "active",
          removal: removal ? {
            reason: removal.reason,
            removedAt: removal.createdAt ?? null,
            adminId: String(removal.adminId),
            previousStatus: removal.previousStatus,
          } : null,
        },
      },
    });
  } catch (error) {
    console.error("Admin job detail:", error);
    res.status(500).json({ success: false, message: "Không tải được nội dung tin tuyển dụng." });
  }
});

// PATCH /api/admin/moderation-console/jobs/:id/close
router.patch("/jobs/:id/close", async (req, res) => {
  try {
    const id = req.params.id;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "Mã tin không hợp lệ." });
      return;
    }
    const updated = await Job.findOneAndUpdate(
      { _id: id, status: "published" },
      { $set: { status: "closed" } },
      { new: true, runValidators: true },
    ).select(jobFields).lean<Record<string, unknown>>().exec();
    if (!updated) {
      const exists = await Job.exists({ _id: id });
      res.status(exists ? 409 : 404).json({
        success: false,
        message: exists ? "Chỉ đóng được tin đang xuất bản. Hãy tải lại." : "Tin không tồn tại.",
      });
      return;
    }
    res.json({ success: true, message: "Đã đóng tin tuyển dụng.", data: { job: jobResponse(updated) } });
  } catch (error) {
    console.error("Admin close job:", error);
    res.status(500).json({ success: false, message: "Không đóng được tin tuyển dụng." });
  }
});


/**
 * POST /api/admin/moderation-console/jobs/:id/remove
 * GỠ TIN VI PHẠM: ẩn tin khỏi tìm kiếm (Job.status="closed") và lưu lý do kiểm duyệt.
 * Không hard-delete Job để các đơn ứng tuyển, phỏng vấn và báo cáo không mất liên kết.
 * Chỉ Admin được phép thực hiện. Cần MongoDB replica set/Atlas để transaction bảo toàn hai bản ghi.
 */
router.post("/jobs/:id/remove", async (req, res) => {
  const id = req.params.id;
  const reason = typeof req.body?.reason === "string" ? req.body.reason.trim() : "";
  if (typeof id !== "string" || !isValidObjectId(id)) {
    res.status(400).json({ success: false, message: "Mã tin không hợp lệ." });
    return;
  }
  if (reason.length < 12 || reason.length > 500) {
    res.status(400).json({
      success: false,
      message: "Vui lòng nhập lý do gỡ tin từ 12 đến 500 ký tự.",
    });
    return;
  }

  let session: Awaited<ReturnType<typeof startSession>> | null = null;
  try {
    // Khởi tạo collection và unique index ngoài transaction nếu lần đầu triển khai.
    await AdminRemovedJob.init();
    session = await startSession();
    const activeSession = session;
    let removedTitle = "";
    await activeSession.withTransaction(async () => {
      const objectId = new Types.ObjectId(id);
      // Không chạy song song các truy vấn trong cùng MongoDB transaction.
      const job = await Job.findById(objectId)
        .select("title status")
        .lean<{ title: string; status: "draft" | "published" | "closed" }>()
        .session(activeSession)
        .exec();
      const previousRemoval = await AdminRemovedJob.findOne({ jobId: objectId })
        .session(activeSession)
        .exec();
      if (!job) throw new RemovalError(404, "Tin tuyển dụng không tồn tại.");
      if (previousRemoval) throw new RemovalError(409, "Tin này đã được Admin gỡ trước đó.");
      if (!["draft", "published", "closed"].includes(job.status)) {
        throw new RemovalError(409, "Trạng thái tin đã thay đổi. Hãy tải lại.");
      }
      removedTitle = job.title;
      const result = await Job.updateOne(
        { _id: objectId, status: job.status },
        { $set: { status: "closed" } },
        { session: activeSession }
      ).exec();
      if (result.matchedCount !== 1) {
        throw new RemovalError(409, "Tin vừa bị thay đổi. Hãy tải lại.");
      }
      await AdminRemovedJob.create([{
        jobId: objectId,
        adminId: new Types.ObjectId(req.authUser!.id),
        reason,
        previousStatus: job.status,
      }], { session: activeSession });
    });
    res.json({
      success: true,
      message: "Đã gỡ tin vi phạm khỏi hệ thống công khai và lưu lịch sử xử lý.",
      data: { id, title: removedTitle, status: "removed" },
    });
  } catch (error) {
    if (error instanceof RemovalError) {
      res.status(error.status).json({ success: false, message: error.message });
      return;
    }
    if (typeof error === "object" && error !== null && "code" in error && error.code === 11000) {
      res.status(409).json({ success: false, message: "Tin đã được gỡ bởi Admin khác." });
      return;
    }
    console.error("Admin remove job:", error);
    res.status(500).json({ success: false, message: "Gỡ tin thất bại. Kiểm tra MongoDB transaction." });
  } finally {
    if (session) await session.endSession();
  }
});

class RemovalError extends Error {
  constructor(public readonly status: number, message: string) {
    super(message);
  }
}

export default router;

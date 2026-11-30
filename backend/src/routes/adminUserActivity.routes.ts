import { Router } from "express";
import { isValidObjectId, Types, type PipelineStage } from "mongoose";

import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { User } from "../models/user.model";
import { JobApplication } from "../models/application.model";
import { CV } from "../models/cv.model";
import { Job } from "../models/job.model";
import { Company } from "../models/company.model";

/**
 * Nhật ký hoạt động dựa trên các bản ghi có thời gian tạo trong MongoDB.
 * Không suy đoán các thao tác chưa được lưu log (đăng nhập, sửa hồ sơ,...).
 * Đăng ký TRƯỚC middleware apiNotFound:
 *   app.use("/api/admin/user-activities", adminUserActivityRoutes);
 */
const router = Router();
router.use(authenticate, authorizeRoles("admin"));

const oneDayMs = 24 * 60 * 60 * 1000;
const tzMs = 7 * 60 * 60 * 1000; // Asia/Ho_Chi_Minh

function parseLocalDate(raw: unknown): Date | null {
  if (typeof raw !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(raw)) return null;
  const localMidnight = new Date(`${raw}T00:00:00+07:00`);
  if (Number.isNaN(localMidnight.getTime())) return null;
  // Phát hiện ngày không tồn tại, ví dụ 2026-02-31.
  const roundTrip = new Date(localMidnight.getTime() + tzMs)
    .toISOString().slice(0, 10);
  return roundTrip === raw ? localMidnight : null;
}

function positiveInt(raw: unknown, fallback: number, max: number): number {
  const parsed = Number(raw);
  return Number.isSafeInteger(parsed) && parsed >= 1
    ? Math.min(parsed, max)
    : fallback;
}

router.get("/:id", async (req, res) => {
  try {
    const userId = req.params.id;
    if (typeof userId !== "string" || !isValidObjectId(userId)) {
      res.status(400).json({ success: false, message: "Mã tài khoản không hợp lệ." });
      return;
    }

    const account = await User.findById(userId)
      .select("role")
      .lean<{ _id: Types.ObjectId; role: string }>()
      .exec();

    if (!account || !["candidate", "recruiter"].includes(account.role)) {
      res.status(404).json({ success: false, message: "Không tìm thấy tài khoản." });
      return;
    }

    const page = positiveInt(req.query.page, 1, 100000);
    const limit = positiveInt(req.query.limit, 10, 50);
    const type = typeof req.query.type === "string" ? req.query.type : "all";
    const allowed = account.role === "candidate"
      ? ["all", "account", "application", "cv"]
      : ["all", "account", "company", "job"];

    if (!allowed.includes(type)) {
      res.status(400).json({ success: false, message: "Loại hoạt động không hợp lệ." });
      return;
    }

    const rawFrom = req.query.from;
    const rawTo = req.query.to;
    if ((rawFrom == null) !== (rawTo == null)) {
      res.status(400).json({ success: false, message: "Cần cung cấp cả ngày bắt đầu và kết thúc." });
      return;
    }
    const from = rawFrom == null ? null : parseLocalDate(rawFrom);
    const to = rawTo == null ? null : parseLocalDate(rawTo);
    if ((rawFrom != null && !from) || (rawTo != null && !to)) {
      res.status(400).json({ success: false, message: "Ngày phải có định dạng YYYY-MM-DD hợp lệ." });
      return;
    }
    if (from && to && from.getTime() > to.getTime()) {
      res.status(400).json({ success: false, message: "Ngày bắt đầu không được sau ngày kết thúc." });
      return;
    }

    // >= ngày bắt đầu 00:00, < ngày sau ngày kết thúc 00:00 (UTC+7).
    const createdAtRange = from && to
      ? { $gte: from, $lt: new Date(to.getTime() + oneDayMs) }
      : undefined;
    const objectId = new Types.ObjectId(userId);
    const show = (kind: string) => type === "all" || type === kind;
    const pipeline: PipelineStage[] = [
      {
        $match: show("account")
          ? { _id: objectId, ...(createdAtRange ? { createdAt: createdAtRange } : {}) }
          : { _id: { $exists: false } },
      },
      {
        $project: {
          _id: 1,
          type: { $literal: "account" },
          title: { $literal: "Tạo tài khoản Salio" },
          description: { $literal: "Đăng ký tài khoản trên hệ thống" },
          status: { $literal: "" },
          at: "$createdAt",
        },
      },
    ];

    function addBranch(
      collection: string,
      match: Record<string, unknown>,
      projection: Record<string, unknown>,
    ) {
      pipeline.push({
        $unionWith: {
          coll: collection,
          pipeline: [
            { $match: { ...match, ...(createdAtRange ? { createdAt: createdAtRange } : {}) } },
            { $project: projection },
          ],
        },
      });
    }

    if (account.role === "candidate") {
      if (show("application")) {
        addBranch(JobApplication.collection.name, { candidateId: objectId }, {
          _id: 1,
          type: { $literal: "application" },
          title: { $concat: ["Ứng tuyển: ", { $ifNull: ["$jobTitleSnapshot", "Tin tuyển dụng"] }] },
          description: { $ifNull: ["$companyNameSnapshot", ""] },
          status: { $ifNull: ["$status", ""] },
          at: "$createdAt",
        });
      }
      if (show("cv")) {
        addBranch(CV.collection.name, { userId: objectId }, {
          _id: 1,
          type: { $literal: "cv" },
          title: { $concat: ["Tải CV: ", { $ifNull: ["$title", { $ifNull: ["$originalFileName", "CV"] }] }] },
          description: { $ifNull: ["$originalFileName", ""] },
          status: { $literal: "" },
          at: "$createdAt",
        });
      }
    } else {
      if (show("company")) {
        addBranch(Company.collection.name, { recruiterId: objectId }, {
          _id: 1,
          type: { $literal: "company" },
          title: { $concat: ["Tạo hồ sơ công ty: ", { $ifNull: ["$name", "Công ty"] }] },
          description: { $ifNull: ["$industry", ""] },
          status: { $ifNull: ["$status", ""] },
          at: "$createdAt",
        });
      }
      if (show("job")) {
        addBranch(Job.collection.name, { recruiterId: objectId }, {
          _id: 1,
          type: { $literal: "job" },
          title: { $concat: ["Tạo tin tuyển dụng: ", { $ifNull: ["$title", "Tin tuyển dụng"] }] },
          description: { $literal: "" },
          status: { $ifNull: ["$status", ""] },
          at: "$createdAt",
        });
      }
    }

    pipeline.push(
      { $match: { at: { $type: "date" } } },
      { $sort: { at: -1, _id: -1 } },
      {
        $facet: {
          items: [{ $skip: (page - 1) * limit }, { $limit: limit }],
          totals: [{ $count: "value" }],
        },
      },
    );

    type ActivityRow = {
      _id: Types.ObjectId;
      type: string;
      title: string;
      description: string;
      status: string;
      at: Date;
    };
    type ActivityResult = { items: ActivityRow[]; totals: { value: number }[] };
    const [result] = await User.aggregate<ActivityResult>(pipeline).exec();
    const total = result?.totals?.[0]?.value ?? 0;

    res.json({
      success: true,
      data: {
        items: (result?.items ?? []).map((item) => ({
          id: String(item._id),
          type: item.type,
          title: item.title,
          description: item.description,
          status: item.status,
          at: item.at,
        })),
        pagination: {
          page,
          limit,
          total,
          totalPages: Math.ceil(total / limit),
        },
      },
    });
  } catch (error) {
    console.error("Admin user activity timeline:", error);
    res.status(500).json({ success: false, message: "Không tải được nhật ký hoạt động." });
  }
});

export default router;

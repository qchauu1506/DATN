import { Router } from "express";
import { isValidObjectId, Types } from "mongoose";

import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { JobCategory } from "../models/jobCategory.model";
import { Job } from "../models/job.model";

/**
 * Route quản lý danh mục độc lập, không thay route /api/job-categories đang dùng.
 * Mount: app.use('/api/admin/category-console', adminCategoryConsoleRoutes)
 */
const router = Router();
router.use(authenticate, authorizeRoles("admin"));

function intQuery(value: unknown, fallback: number, max: number): number {
  const num = Number(value);
  return Number.isSafeInteger(num) && num > 0 ? Math.min(num, max) : fallback;
}
function escapeRegex(value: string): string {
  return value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}
function cleanName(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const name = raw.trim().replace(/\s+/g, " ");
  return name.length >= 2 && name.length <= 100 ? name : null;
}
function slugify(name: string): string {
  return name.toLowerCase()
    .replace(/đ/g, "d")
    .normalize("NFD").replace(/[\u0300-\u036f]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}
function asCategory(doc: { _id: unknown; get: (key: string) => unknown }, jobCount = 0) {
  return {
    id: String(doc._id),
    name: String(doc.get("name") ?? ""),
    slug: String(doc.get("slug") ?? ""),
    isActive: doc.get("isActive") !== false,
    createdAt: doc.get("createdAt") ?? null,
    updatedAt: doc.get("updatedAt") ?? null,
    jobCount,
  };
}
function errorResponse(res: import("express").Response, error: unknown) {
  const code = typeof error === "object" && error !== null && "code" in error
    ? (error as { code?: unknown }).code : null;
  if (code === 11000) {
    res.status(409).json({ success: false, message: "Tên hoặc mã danh mục đã tồn tại." });
    return;
  }
  console.error("Admin category console:", error);
  res.status(500).json({ success: false, message: "Không thể xử lý danh mục. Vui lòng thử lại." });
}

// GET /api/admin/category-console?page=1&limit=10&keyword=&status=
router.get("/", async (req, res) => {
  try {
    const page = intQuery(req.query.page, 1, 100000);
    const limit = intQuery(req.query.limit, 10, 30);
    const keyword = typeof req.query.keyword === "string" ? req.query.keyword.trim().slice(0, 100) : "";
    const status = typeof req.query.status === "string" ? req.query.status : "";
    if (status && status !== "active" && status !== "hidden") {
      res.status(400).json({ success: false, message: "Bộ lọc trạng thái không hợp lệ." });
      return;
    }
    const filter: Record<string, unknown> = {};
    if (status) filter.isActive = status === "active";
    if (keyword) filter.name = { $regex: escapeRegex(keyword), $options: "i" };

    const [items, total, active, hidden] = await Promise.all([
      JobCategory.find(filter).sort({ name: 1, _id: 1 })
        .skip((page - 1) * limit).limit(limit).exec(),
      JobCategory.countDocuments(filter).exec(),
      JobCategory.countDocuments({ isActive: { $ne: false } }).exec(),
      JobCategory.countDocuments({ isActive: false }).exec(),
    ]);
    const ids = items.map(item => new Types.ObjectId(String(item._id)));
    const counts = ids.length
      ? await Job.aggregate<{ _id: Types.ObjectId; count: number }>([
          { $match: { categoryId: { $in: ids } } },
          { $group: { _id: "$categoryId", count: { $sum: 1 } } },
        ])
      : [];
    const jobsByCategory = new Map(counts.map(x => [String(x._id), x.count]));

    res.json({
      success: true,
      data: {
        categories: items.map(item => asCategory(item, jobsByCategory.get(String(item._id)) ?? 0)),
        pagination: { page, limit, total, totalPages: Math.ceil(total / limit) },
        stats: { total: active + hidden, active, hidden },
      },
    });
  } catch (error) { errorResponse(res, error); }
});

// POST /api/admin/category-console  {name}
router.post("/", async (req, res) => {
  try {
    const name = cleanName(req.body?.name);
    if (!name) {
      res.status(400).json({ success: false, message: "Tên danh mục cần từ 2 đến 100 ký tự." });
      return;
    }
    const slug = slugify(name);
    if (!slug) {
      res.status(400).json({ success: false, message: "Tên danh mục cần có ít nhất một chữ cái hoặc chữ số hợp lệ." });
      return;
    }
    const duplicate = await JobCategory.exists({
      $or: [{ name: new RegExp(`^${escapeRegex(name)}$`, "i") }, { slug }],
    });
    if (duplicate) {
      res.status(409).json({ success: false, message: "Danh mục đã tồn tại." });
      return;
    }
    const created = await JobCategory.create({ name, slug, isActive: true });
    res.status(201).json({ success: true, message: "Đã tạo danh mục.", data: { category: asCategory(created) } });
  } catch (error) { errorResponse(res, error); }
});

// PATCH /api/admin/category-console/:id  {name}
router.patch("/:id", async (req, res) => {
  try {
    const id = req.params.id;
    const name = cleanName(req.body?.name);
    if (typeof id !== "string" || !isValidObjectId(id) || !name) {
      res.status(400).json({ success: false, message: "ID hoặc tên danh mục không hợp lệ." });
      return;
    }
    const category = await JobCategory.findById(id).exec();
    if (!category) {
      res.status(404).json({ success: false, message: "Không tìm thấy danh mục." });
      return;
    }
    const duplicate = await JobCategory.exists({
      _id: { $ne: category._id },
      name: new RegExp(`^${escapeRegex(name)}$`, "i"),
    });
    if (duplicate) {
      res.status(409).json({ success: false, message: "Tên danh mục đã tồn tại." });
      return;
    }
    // Giữ slug cũ: tránh làm hỏng đường dẫn và các liên kết hiện có.
    category.set("name", name);
    await category.save();
    res.json({ success: true, message: "Đã cập nhật tên danh mục.", data: { category: asCategory(category) } });
  } catch (error) { errorResponse(res, error); }
});

// PATCH /api/admin/category-console/:id/status  {isActive:true|false}
router.patch("/:id/status", async (req, res) => {
  try {
    const id = req.params.id;
    const next = req.body?.isActive;
    if (typeof id !== "string" || !isValidObjectId(id) || typeof next !== "boolean") {
      res.status(400).json({ success: false, message: "ID hoặc trạng thái không hợp lệ." });
      return;
    }
    const category = await JobCategory.findById(id).exec();
    if (!category) {
      res.status(404).json({ success: false, message: "Không tìm thấy danh mục." });
      return;
    }
    category.set("isActive", next);
    await category.save();
    res.json({
      success: true,
      message: next ? "Đã hiện lại danh mục." : "Đã ẩn danh mục.",
      data: { category: asCategory(category) },
    });
  } catch (error) { errorResponse(res, error); }
});

export default router;

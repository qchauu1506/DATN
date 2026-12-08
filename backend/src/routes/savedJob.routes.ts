import { Router, type Request, type Response } from "express";
import { Types } from "mongoose";
import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { SavedJob } from "../models/savedJob.model";
import { AdminRemovedJob } from "../models/adminRemovedJob.model";
import { getPublicJob, JobError } from "../services/job.service";

// Mount: app.use("/api/saved-jobs", savedJobRoutes);
const router = Router();
router.use(authenticate, authorizeRoles("candidate"));
router.use((_req: Request, res: Response, next) => {
  res.setHeader("Cache-Control", "no-store");
  next();
});

function fail(res: Response, status: number, message: string): void {
  res.status(status).json({ success: false, message });
}
function candidateId(req: Request) { return new Types.ObjectId(req.authUser!.id); }
function readId(req: Request, res: Response): string | null {
  const id = req.params.jobId;
  if (typeof id !== "string" || !/^[a-fA-F0-9]{24}$/.test(id)) {
    fail(res, 400, "ID tin tuyển dụng không hợp lệ."); return null;
  }
  return id.toLowerCase();
}
function positiveInt(value: unknown, fallback: number, max: number): number | null {
  if (value === undefined) return fallback;
  if (typeof value !== "string" || !/^\d+$/.test(value)) return null;
  const n = Number(value);
  return Number.isSafeInteger(n) && n >= 1 && n <= max ? n : null;
}
function handle(res: Response, error: unknown): void {
  if (error instanceof JobError) { fail(res, error.statusCode, error.message); return; }
  console.error("Saved jobs API:", error);
  fail(res, 500, "Không thể xử lý việc làm đã lưu. Vui lòng thử lại.");
}
async function publicJob(id: string) {
  if (await AdminRemovedJob.exists({ jobId: id })) return null;
  try { return await getPublicJob(id); }
  catch (error) {
    if (error instanceof JobError && error.statusCode === 404) return null;
    throw error;
  }
}

// Trả ID để tất cả card đồng bộ dấu lưu.
router.get("/ids", async (req: Request, res: Response): Promise<void> => {
  try {
    const rows = await SavedJob.find({ candidateId: candidateId(req) }).select("jobId");
    res.json({ success: true, data: { ids: rows.map(row => String(row.jobId)) } });
  } catch (error) { handle(res, error); }
});

// Danh sách phân trang. Tin bị đóng/gỡ/hết hạn vẫn có thể bỏ lưu,
// nhưng không trả nội dung công khai của tin không còn khả dụng.
router.get("/", async (req: Request, res: Response): Promise<void> => {
  try {
    const page = positiveInt(req.query.page, 1, 100000);
    const limit = positiveInt(req.query.limit, 12, 30);
    if (page === null || limit === null) { fail(res, 400, "Tham số phân trang không hợp lệ."); return; }
    const filter = { candidateId: candidateId(req) };
    const [rows, total] = await Promise.all([
      SavedJob.find(filter).sort({ createdAt: -1, _id: -1 }).skip((page - 1) * limit).limit(limit),
      SavedJob.countDocuments(filter),
    ]);
    const items = await Promise.all(rows.map(async row => {
      const id = String(row.jobId);
      const job = await publicJob(id);
      return { jobId: id, titleSnapshot: row.titleSnapshot, savedAt: row.createdAt, available: job !== null, job };
    }));
    res.json({ success: true, data: { items, pagination: { page, limit, total, totalPages: Math.ceil(total / limit) } } });
  } catch (error) { handle(res, error); }
});

// PUT và DELETE là idempotent: bấm lại không tạo bản ghi trùng.
router.put("/:jobId", async (req: Request, res: Response): Promise<void> => {
  const id = readId(req, res);
  if (!id) return;
  try {
    const filter = { candidateId: candidateId(req), jobId: new Types.ObjectId(id) };
    if (await SavedJob.exists(filter)) { res.json({ success: true, data: { saved: true } }); return; }
    const job = await publicJob(id);
    if (!job) { fail(res, 404, "Tin tuyển dụng hiện không còn khả dụng."); return; }
    try {
      await SavedJob.updateOne(filter, { $setOnInsert: { titleSnapshot: job.title } }, { upsert: true, runValidators: true });
    } catch (error) {
      // Hai yêu cầu cùng lúc vẫn chỉ tạo một bản ghi.
      if (!(typeof error === "object" && error !== null && "code" in error && error.code === 11000 && await SavedJob.exists(filter))) throw error;
    }
    res.json({ success: true, data: { saved: true } });
  } catch (error) { handle(res, error); }
});
router.delete("/:jobId", async (req: Request, res: Response): Promise<void> => {
  const id = readId(req, res);
  if (!id) return;
  try {
    await SavedJob.deleteOne({ candidateId: candidateId(req), jobId: id });
    res.json({ success: true, data: { saved: false } });
  } catch (error) { handle(res, error); }
});
export default router;

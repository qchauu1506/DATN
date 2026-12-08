import { Router, raw } from "express";
import type { Request, Response } from "express";
import { isValidObjectId } from "mongoose";
import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { Job } from "../models/job.model";
import { Company } from "../models/company.model";
import { JobMedia } from "../models/jobMedia.model";
import { AdminRemovedJob } from "../models/adminRemovedJob.model";

const router = Router();
const recruiterOnly = [authenticate, authorizeRoles("recruiter")];
const maxBytes = 2 * 1024 * 1024;

function fail(res: Response, status: number, message: string): void {
  res.status(status).json({ success: false, message });
}

function readId(req: Request, res: Response): string | null {
  const id = req.params.id;
  if (typeof id !== "string" || !isValidObjectId(id)) {
    fail(res, 400, "ID tin tuyển dụng không hợp lệ.");
    return null;
  }
  return id;
}

function validSignature(bytes: Buffer, mime: string): boolean {
  if (mime === "image/jpeg") return bytes.length >= 3 && bytes[0] === 255 && bytes[1] === 216 && bytes[2] === 255;
  if (mime === "image/png") return bytes.length >= 8 && bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]));
  if (mime === "image/webp") return bytes.length >= 12 && bytes.toString("ascii", 0, 4) === "RIFF" && bytes.toString("ascii", 8, 12) === "WEBP";
  return false;
}

async function ownerJob(req: Request, res: Response, write: boolean) {
  const id = readId(req, res);
  if (!id) return null;
  const job = await Job.findOne({ _id: id, recruiterId: req.authUser!.id }).select("_id companyId");
  if (!job) { fail(res, 404, "Không tìm thấy tin tuyển dụng của bạn."); return null; }
  const company = await Company.findOne({ _id: job.companyId, recruiterId: req.authUser!.id }).select("status");
  if (!company) { fail(res, 404, "Không tìm thấy công ty của bạn."); return null; }
  if (write && (company.status === "suspended" || await AdminRemovedJob.exists({ jobId: job._id }))) {
    fail(res, 403, "Không thể đổi ảnh của công ty bị khóa hoặc tin bị Admin gỡ.");
    return null;
  }
  return job;
}

async function sendCover(res: Response, id: string): Promise<void> {
  const media = await JobMedia.findOne({ jobId: id }).select("+coverData coverContentType");
  res.setHeader("Cache-Control", "no-store");
  if (!media?.coverData) { res.status(204).end(); return; }
  res.setHeader("Content-Type", media.coverContentType);
  res.setHeader("X-Content-Type-Options", "nosniff");
  res.send(Buffer.from(media.coverData));
}

// Recruiter xem ảnh của tin mình, kể cả bản nháp.
router.get("/mine/:id/cover", recruiterOnly, async (req: Request, res: Response): Promise<void> => {
  try {
    const job = await ownerJob(req, res, false);
    if (job) await sendCover(res, String(job._id));
  } catch (error) { console.error("Read own job cover:", error); fail(res, 500, "Không tải được ảnh tin tuyển dụng."); }
});

router.put("/mine/:id/cover", recruiterOnly, raw({ type: ["image/jpeg", "image/png", "image/webp"], limit: "2mb" }), async (req: Request, res: Response): Promise<void> => {
  try {
    const job = await ownerJob(req, res, true);
    if (!job) return;
    const mime = String(req.headers["content-type"] ?? "").split(";")[0].trim().toLowerCase();
    const bytes: unknown = req.body;
    if (!Buffer.isBuffer(bytes) || bytes.length > maxBytes || !validSignature(bytes, mime)) {
      fail(res, 400, "Chỉ nhận ảnh JPG, PNG hoặc WebP hợp lệ, tối đa 2 MB."); return;
    }
    await JobMedia.findOneAndUpdate({ jobId: job._id }, { $set: { coverData: bytes, coverContentType: mime } }, { upsert: true, new: true, runValidators: true });
    res.json({ success: true, message: "Đã lưu ảnh tin tuyển dụng." });
  } catch (error) { console.error("Upload job cover:", error); fail(res, 500, "Không lưu được ảnh tin tuyển dụng."); }
});

router.delete("/mine/:id/cover", recruiterOnly, async (req: Request, res: Response): Promise<void> => {
  try {
    const job = await ownerJob(req, res, true);
    if (!job) return;
    await JobMedia.deleteOne({ jobId: job._id });
    res.json({ success: true, message: "Đã xóa ảnh tin tuyển dụng." });
  } catch (error) { console.error("Delete job cover:", error); fail(res, 500, "Không xóa được ảnh tin tuyển dụng."); }
});

// Công khai: chỉ ảnh của tin đang tuyển, còn hạn, công ty hoạt động.
router.get("/:id/cover", async (req: Request, res: Response): Promise<void> => {
  try {
    const id = readId(req, res);
    if (!id) return;
    const job = await Job.findOne({ _id: id, status: "published", applicationDeadline: { $gt: new Date() } }).select("_id companyId");
    if (!job || !await Company.exists({ _id: job.companyId, status: { $ne: "suspended" } }) || await AdminRemovedJob.exists({ jobId: job._id })) {
      fail(res, 404, "Tin tuyển dụng không còn hiển thị."); return;
    }
    await sendCover(res, id);
  } catch (error) { console.error("Read public job cover:", error); fail(res, 500, "Không tải được ảnh tin tuyển dụng."); }
});

export default router;

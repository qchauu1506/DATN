import { Router, type Response } from "express";
import { Types, isValidObjectId } from "mongoose";

import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { Job } from "../models/job.model";
import { JobApplication } from "../models/application.model";
import { UserAvatar } from "../models/userAvatar.model";

// GET /api/recruiter/candidate-avatars/:candidateId
// Chỉ cho phép xem ảnh của ứng viên thực sự đã nộp đơn vào tin của recruiter.
const router = Router();
router.use(authenticate, authorizeRoles("recruiter"));

// Đọc ảnh theo hydrated document; tránh BSON Binary khi dùng lean().
async function returnAvatar(userId: Types.ObjectId, res: Response) {
  const avatar = await UserAvatar.findOne({ userId })
    .select("+data contentType")
    .exec();
  if (!avatar) {
    res.status(404).json({ success: false, message: "Ứng viên chưa có ảnh đại diện." });
    return;
  }
  const raw: unknown = avatar.get("data");
  let bytes: Buffer | null = null;
  if (Buffer.isBuffer(raw)) bytes = raw;
  else if (raw instanceof Uint8Array) bytes = Buffer.from(raw);
  else if (raw && typeof raw === "object" && "buffer" in raw) {
    const inner: unknown = (raw as { buffer?: unknown }).buffer;
    if (Buffer.isBuffer(inner)) bytes = inner;
    else if (inner instanceof Uint8Array) bytes = Buffer.from(inner);
    else if (inner instanceof ArrayBuffer) bytes = Buffer.from(inner);
  }
  if (!bytes || bytes.length === 0) {
    res.status(500).json({ success: false, message: "Dữ liệu avatar không hợp lệ." });
    return;
  }
  const contentType: unknown = avatar.get("contentType");
  const supported = ["image/jpeg", "image/png", "image/webp"];
  const mime = typeof contentType === "string" && supported.includes(contentType)
    ? contentType : "image/jpeg";
  res.setHeader("Content-Type", mime);
  res.setHeader("Cache-Control", "private, no-store");
  res.setHeader("X-Content-Type-Options", "nosniff");
  res.end(bytes);
}

// Có thể dùng applicationId đang có sẵn trong RecruiterApplication (app.id),
// không cần thêm field candidateId vào model Flutter hiện tại.
router.get("/application/:applicationId", async (req, res) => {
  try {
    const id = req.params.applicationId;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "Mã đơn không hợp lệ." });
      return;
    }

    const application = await JobApplication.findById(new Types.ObjectId(id))
      .select("candidateId jobId")
      .lean<{ candidateId: Types.ObjectId; jobId: Types.ObjectId }>()
      .exec();
    if (!application) {
      res.status(404).json({ success: false, message: "Không tìm thấy hồ sơ phù hợp." });
      return;
    }

    const ownsJob = await Job.exists({
      _id: application.jobId,
      recruiterId: new Types.ObjectId(req.authUser!.id),
    });
    if (!ownsJob) {
      res.status(404).json({ success: false, message: "Không tìm thấy hồ sơ phù hợp." });
      return;
    }

    await returnAvatar(application.candidateId, res);
  } catch (error) {
    console.error("Recruiter application avatar:", error);
    res.status(500).json({ success: false, message: "Không tải được ảnh đại diện." });
  }
});

router.get("/:candidateId", async (req, res) => {
  try {
    const id = req.params.candidateId;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "Mã ứng viên không hợp lệ." });
      return;
    }

    const recruiterId = new Types.ObjectId(req.authUser!.id);
    const candidateId = new Types.ObjectId(id);

    const jobs = await Job.find({ recruiterId })
      .select("_id")
      .lean<Array<{ _id: Types.ObjectId }>>()
      .exec();
    if (jobs.length === 0) {
      res.status(404).json({ success: false, message: "Không tìm thấy ứng viên phù hợp." });
      return;
    }

    const applied = await JobApplication.exists({
      candidateId,
      jobId: { $in: jobs.map((job) => job._id) },
    });
    if (!applied) {
      // Không tiết lộ tài khoản này tồn tại hay không.
      res.status(404).json({ success: false, message: "Không tìm thấy ứng viên phù hợp." });
      return;
    }

    await returnAvatar(candidateId, res);
  } catch (error) {
    console.error("Recruiter candidate avatar:", error);
    res.status(500).json({ success: false, message: "Không tải được ảnh đại diện." });
  }
});

export default router;

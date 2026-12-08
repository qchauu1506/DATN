import { Router } from "express";
import type { Request, Response, NextFunction } from "express";
import { Types } from "mongoose";
import { z } from "zod";
import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { Company } from "../models/company.model";
import { CompanyReview } from "../models/companyReview.model";
import type { ICompanyReview } from "../models/companyReview.model";

const router = Router();
const candidateOnly = [authenticate, authorizeRoles("candidate")];
const adminOnly = [authenticate, authorizeRoles("admin")];
const objectId = z.string().regex(/^[a-fA-F0-9]{24}$/);
const paging = z.strictObject({
  page: z.coerce.number().int().min(1).max(10000).default(1),
  limit: z.coerce.number().int().min(1).max(30).default(5),
});
const reviewInput = z.strictObject({
  rating: z.number().int().min(1).max(5),
  comment: z.string().trim().max(1500).default(""),
});
const moderationInput = z.strictObject({
  status: z.enum(["visible", "hidden"]),
  reason: z.string().trim().min(5).max(1000),
  expectedUpdatedAt: z.iso.datetime({ offset: true }).optional(),
});

function error(res: Response, status: number, message: string): void {
  res.status(status).json({ success: false, message });
}
function safe(handler: (req: Request, res: Response) => Promise<void>) {
  return (req: Request, res: Response, next: NextFunction): void => {
    handler(req, res).catch(next);
  };
}
async function activeCompany(req: Request, res: Response): Promise<Types.ObjectId | null> {
  const id = objectId.safeParse(req.params.companyId);
  if (!id.success) { error(res, 400, "Mã công ty không hợp lệ."); return null; }
  const companyId = new Types.ObjectId(id.data);
  if (!(await Company.exists({ _id: companyId, status: { $ne: "suspended" } }))) {
    error(res, 404, "Không tìm thấy công ty đang hoạt động."); return null;
  }
  return companyId;
}
function format(review: ICompanyReview & { _id: Types.ObjectId }) {
  return { id: String(review._id), rating: review.rating, comment: review.comment,
    createdAt: review.createdAt, updatedAt: review.updatedAt };
}

// Công khai: thống kê và danh sách nhận xét, không trả candidateId/email.
router.get("/:companyId", safe(async (req, res) => {
  const companyId = await activeCompany(req, res);
  if (!companyId) return;
  const parsed = paging.safeParse(req.query);
  if (!parsed.success) { error(res, 400, "Phân trang không hợp lệ."); return; }
  const { page, limit } = parsed.data;
  const filter = { companyId, status: "visible" as const };
  const [groups, reviews] = await Promise.all([
    CompanyReview.aggregate<{ _id: number; count: number }>([
      { $match: filter }, { $group: { _id: "$rating", count: { $sum: 1 } } },
    ]),
    CompanyReview.find(filter).sort({ createdAt: -1, _id: -1 })
      .skip((page - 1) * limit).limit(limit)
      .select("rating comment createdAt updatedAt").exec(),
  ]);
  const distribution: Record<string, number> = { "1": 0, "2": 0, "3": 0, "4": 0, "5": 0 };
  let count = 0; let sum = 0;
  for (const group of groups) {
    distribution[String(group._id)] = group.count;
    count += group.count; sum += group._id * group.count;
  }
  res.json({ success: true, data: {
    average: count ? Math.round(sum / count * 10) / 10 : 0,
    count, distribution, reviews: reviews.map(format),
    pagination: { page, limit, total: count, totalPages: Math.ceil(count / limit) },
  } });
}));

// Candidate: đọc đánh giá của chính mình, kể cả khi đã bị ẩn.
router.get("/:companyId/mine", candidateOnly, safe(async (req, res) => {
  const companyId = await activeCompany(req, res);
  if (!companyId) return;
  const review = await CompanyReview.findOne({ companyId, candidateId: req.authUser!.id });
  res.json({ success: true, data: { review: review ? { ...format(review), status: review.status } : null } });
}));

// Candidate: tạo hoặc chỉnh sửa đánh giá của mình.
router.put("/:companyId/mine", candidateOnly, safe(async (req, res) => {
  const companyId = await activeCompany(req, res);
  if (!companyId) return;
  const parsed = reviewInput.safeParse(req.body);
  if (!parsed.success) { error(res, 400, "Chọn từ 1 đến 5 sao; nhận xét tối đa 1500 ký tự."); return; }
  const candidateId = new Types.ObjectId(req.authUser!.id);
  const existing = await CompanyReview.findOne({ companyId, candidateId }).select("_id status");
  if (existing?.status === "hidden") {
    error(res, 403, "Đánh giá đang bị ẩn bởi Admin, không thể chỉnh sửa."); return;
  }
  try {
    // Điều kiện status ngăn việc sửa đánh giá đã bị ẩn trong lúc gửi.
    const review = existing
      ? await CompanyReview.findOneAndUpdate({ _id: existing._id, status: "visible" },
          { $set: parsed.data }, { new: true, runValidators: true })
      : await CompanyReview.create({ companyId, candidateId, ...parsed.data });
    if (!review) { error(res, 409, "Trạng thái đánh giá đã thay đổi. Hãy tải lại."); return; }
    res.status(existing ? 200 : 201).json({ success: true, message: "Đã lưu đánh giá.", data: { review: format(review) } });
  } catch (err) {
    if (typeof err === "object" && err !== null && "code" in err && err.code === 11000) {
      error(res, 409, "Bạn đã có đánh giá. Hãy tải lại trước khi chỉnh sửa."); return;
    }
    throw err;
  }
}));

// Chỉ Admin: chuẩn bị API ẩn/khôi phục cho bước kiểm duyệt tiếp theo.
// Không xóa bản ghi và không cấp quyền này cho Recruiter.
router.patch("/moderation/:reviewId", adminOnly, safe(async (req, res) => {
  const id = objectId.safeParse(req.params.reviewId);
  const parsed = moderationInput.safeParse(req.body);
  if (!id.success || !parsed.success) { error(res, 400, "Dữ liệu kiểm duyệt không hợp lệ."); return; }
  const review = await CompanyReview.findOneAndUpdate({
    _id: id.data,
    ...(parsed.data.expectedUpdatedAt ? { updatedAt: new Date(parsed.data.expectedUpdatedAt) } : {}),
  }, { $set: {
    status: parsed.data.status, moderationReason: parsed.data.reason,
    moderatedBy: new Types.ObjectId(req.authUser!.id), moderatedAt: new Date(),
  } }, { new: true, runValidators: true });
  if (!review) {
    if (await CompanyReview.exists({ _id: id.data })) {
      error(res, 409, "Đánh giá đã thay đổi. Hãy tải lại trước khi kiểm duyệt."); return;
    }
    error(res, 404, "Không tìm thấy đánh giá."); return;
  }
  res.json({ success: true, data: { id: String(review._id), status: review.status } });
}));

export default router;

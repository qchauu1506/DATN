import { Router, raw } from "express";
import type { Request, Response } from "express";
import { Types, isValidObjectId } from "mongoose";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import { Company } from "../models/company.model";
import { Job } from "../models/job.model";
import { CompanyMedia } from "../models/companyMedia.model";

// Không thay đổi model Company hiện tại.
// Ảnh được lưu trong collection riêng.

import companyReviewRoutes from "./companyReview.routes";

const router = Router();
router.use("/reviews", companyReviewRoutes);

const recruiterOnly = [
  authenticate,
  authorizeRoles("recruiter"),
];

type Kind = "logo" | "cover";

function validKind(value: unknown): value is Kind {
  return value === "logo" || value === "cover";
}

function validSignature(
  buffer: Buffer,
  mime: string
): boolean {
  if (mime === "image/png") {
    return (
      buffer.length >= 8 &&
      buffer.subarray(0, 8).equals(
        Buffer.from([137, 80, 78, 71, 13, 10, 26, 10])
      )
    );
  }

  if (mime === "image/jpeg") {
    return (
      buffer.length >= 3 &&
      buffer[0] === 0xff &&
      buffer[1] === 0xd8 &&
      buffer[2] === 0xff
    );
  }

  if (mime === "image/webp") {
    return (
      buffer.length >= 12 &&
      buffer.toString("ascii", 0, 4) === "RIFF" &&
      buffer.toString("ascii", 8, 12) === "WEBP"
    );
  }

  return false;
}

// ======================================================
// 1. LẤY THÔNG TIN HÌNH ẢNH CÔNG TY CỦA RECRUITER
// GET /api/company-media/me
// ======================================================

router.get(
  "/me",
  recruiterOnly,
  async (req: Request, res: Response): Promise<void> => {
    try {
      const company = await Company.findOne({
        recruiterId: req.authUser!.id,
      })
        .select("_id name status logoUrl")
        .exec();

      if (!company) {
        res.status(404).json({
          success: false,
          message: "Bạn chưa có hồ sơ công ty.",
        });
        return;
      }

      const media = await CompanyMedia.findOne({
        companyId: company._id,
      })
        .select("logoContentType coverContentType")
        .exec();

      res.json({
        success: true,
        data: {
          companyId: String(company._id),
          hasLogo: Boolean(media?.logoContentType),
          hasCover: Boolean(media?.coverContentType),
          logoUrl: company.logoUrl ?? "",
        },
      });
    } catch (error) {
      console.error("Company media me:", error);

      res.status(500).json({
        success: false,
        message: "Không tải được hình ảnh công ty.",
      });
    }
  }
);

// ======================================================
// 2. CẬP NHẬT LOGO HOẶC ẢNH BÌA
// PUT /api/company-media/logo
// PUT /api/company-media/cover
// Body: bytes ảnh, không phải multipart
// ======================================================

router.put(
  "/:kind",
  recruiterOnly,
  raw({
    type: ["image/jpeg", "image/png", "image/webp"],
    limit: "5mb",
  }),
  async (req: Request, res: Response): Promise<void> => {
    try {
      const kind = req.params.kind;

      if (!validKind(kind)) {
        res.status(400).json({
          success: false,
          message: "Loại ảnh không hợp lệ.",
        });
        return;
      }

      const company = await Company.findOne({
        recruiterId: req.authUser!.id,
      })
        .select("_id status")
        .exec();

      if (!company) {
        res.status(404).json({
          success: false,
          message: "Bạn cần tạo hồ sơ công ty trước.",
        });
        return;
      }

      if (company.status === "suspended") {
        res.status(403).json({
          success: false,
          message: "Công ty đang bị khóa.",
        });
        return;
      }

      const bytes: unknown = req.body;

      const mime = String(
        req.headers["content-type"] ?? ""
      )
        .split(";")[0]
        .trim()
        .toLowerCase();

      const maxBytes =
        kind === "logo"
          ? 2 * 1024 * 1024
          : 5 * 1024 * 1024;

      if (
        !Buffer.isBuffer(bytes) ||
        bytes.length === 0 ||
        bytes.length > maxBytes ||
        !validSignature(bytes, mime)
      ) {
        res.status(400).json({
          success: false,
          message:
            "Ảnh không hợp lệ. Chỉ nhận JPG, PNG, WebP (logo 2MB, ảnh bìa 5MB).",
        });
        return;
      }

      const patch =
        kind === "logo"
          ? {
              logoData: bytes,
              logoContentType: mime,
            }
          : {
              coverData: bytes,
              coverContentType: mime,
            };

      await CompanyMedia.findOneAndUpdate(
        { companyId: company._id },
        { $set: patch },
        {
          upsert: true,
          new: true,
          runValidators: true,
        }
      );

      res.json({
        success: true,
        message:
          kind === "logo"
            ? "Đã cập nhật logo."
            : "Đã cập nhật ảnh bìa.",
      });
    } catch (error) {
      console.error("Company media upload:", error);

      res.status(500).json({
        success: false,
        message: "Không lưu được ảnh công ty.",
      });
    }
  }
);

// ======================================================
// 3. XEM HỒ SƠ CÔNG TY TỪ TIN TUYỂN DỤNG
// GET /api/company-media/public/from-job/:jobId
// ======================================================

router.get(
  "/public/from-job/:jobId",
  async (req: Request, res: Response): Promise<void> => {
    try {
      const id = req.params.jobId;

      if (
        typeof id !== "string" ||
        !isValidObjectId(id)
      ) {
        res.status(400).json({
          success: false,
          message: "Mã tin không hợp lệ.",
        });
        return;
      }

      const now = new Date();

      const job = await Job.findOne({
        _id: new Types.ObjectId(id),
        status: "published",
        applicationDeadline: { $gt: now },
      })
        .select("companyId")
        .exec();

      if (!job) {
        res.status(404).json({
          success: false,
          message: "Tin tuyển dụng không còn hiển thị.",
        });
        return;
      }

      const company = await Company.findOne({
        _id: job.companyId,
        status: { $ne: "suspended" },
      })
        .select(
          "name industry description address website logoUrl companySize email phone city"
        )
        .exec();

      if (!company) {
        res.status(404).json({
          success: false,
          message: "Công ty không còn hiển thị.",
        });
        return;
      }

      const media = await CompanyMedia.findOne({
        companyId: company._id,
      })
        .select("logoContentType coverContentType")
        .exec();

      const jobs = await Job.find({
        companyId: company._id,
        status: "published",
        applicationDeadline: { $gt: now },
      })
        .select(
          "title location employmentType applicationDeadline salaryMin salaryMax salaryNegotiable"
        )
        .sort({ publishedAt: -1 })
        .limit(20)
        .exec();

      res.json({
        success: true,
        data: {
          company: {
            id: String(company._id),
            name: company.name,
            industry: company.industry,
            description: company.description,
            address: company.address,
            website: company.website,
            companySize: company.companySize,
            email: company.email ?? "",
            phone: company.phone ?? "",
            city: company.city ?? "",
            logoUrl: company.logoUrl ?? "",
            hasLogo: Boolean(media?.logoContentType),
            hasCover: Boolean(media?.coverContentType),
          },

          jobs: jobs.map((j) => ({
            id: String(j._id),
            title: j.title,
            location: j.location,
            employmentType: j.employmentType,
            applicationDeadline: j.applicationDeadline,
            salaryMin: j.salaryMin ?? null,
            salaryMax: j.salaryMax ?? null,
            salaryNegotiable: j.salaryNegotiable ?? false,
          })),
        },
      });
    } catch (error) {
      console.error("Public company profile:", error);

      res.status(500).json({
        success: false,
        message: "Không tải được công ty.",
      });
    }
  }
);

// ======================================================
// 4. RECRUITER XEM HỒ SƠ CÔNG TY CỦA CHÍNH MÌNH
// GET /api/company-media/me/profile
// API BỔ SUNG MỚI
// ======================================================

router.get(
  "/me/profile",
  recruiterOnly,
  async (req: Request, res: Response): Promise<void> => {
    try {
      const company = await Company.findOne({
        recruiterId: req.authUser!.id,
      })
        .select(
          "name industry description address website logoUrl status companySize email phone city taxCode"
        )
        .exec();

      if (!company) {
        res.status(404).json({
          success: false,
          message: "Bạn chưa có hồ sơ công ty.",
        });
        return;
      }

      const media = await CompanyMedia.findOne({
        companyId: company._id,
      })
        .select("logoContentType coverContentType")
        .exec();

      const now = new Date();

      const jobs =
        company.status === "suspended"
          ? []
          : await Job.find({
              companyId: company._id,
              status: "published",
              applicationDeadline: { $gt: now },
            })
              .select(
                "title location employmentType applicationDeadline salaryMin salaryMax salaryNegotiable"
              )
              .sort({ publishedAt: -1 })
              .limit(20)
              .exec();

      res.json({
        success: true,
        data: {
          company: {
            id: String(company._id),
            name: company.name,
            industry: company.industry,
            description: company.description,
            address: company.address,
            website: company.website,
            companySize: company.companySize,
            email: company.email ?? "",
            phone: company.phone ?? "",
            city: company.city ?? "",
            taxCode: company.taxCode ?? "",
            status: company.status,
            logoUrl: company.logoUrl ?? "",
            hasLogo: Boolean(media?.logoContentType),
            hasCover: Boolean(media?.coverContentType),
          },

          jobs: jobs.map((j) => ({
            id: String(j._id),
            title: j.title,
            location: j.location,
            employmentType: j.employmentType,
            applicationDeadline: j.applicationDeadline,
            salaryMin: j.salaryMin ?? null,
            salaryMax: j.salaryMax ?? null,
            salaryNegotiable: j.salaryNegotiable ?? false,
          })),
        },
      });
    } catch (error) {
      console.error("Recruiter company profile:", error);

      res.status(500).json({
        success: false,
        message: "Không tải được hồ sơ công ty.",
      });
    }
  }
);

// ======================================================
// 5. LẤY ẢNH CÔNG TY CÔNG KHAI
// GET /api/company-media/:companyId/logo
// GET /api/company-media/:companyId/cover
// ======================================================

// ======================================================
// DANH BẠ CÔNG TY CÔNG KHAI - TÌM KIẾM THEO TÊN
// ======================================================
function publicPage(value: unknown, fallback: number, max: number): number | null {
  if (value === undefined) return fallback;
  if (typeof value !== "string" || !/^\d+$/.test(value)) return null;
  const n = Number(value);
  return Number.isSafeInteger(n) && n >= 1 && n <= max ? n : null;
}

router.get("/public/companies", async (req: Request, res: Response): Promise<void> => {
  try {
    const page = publicPage(req.query.page, 1, 100000);
    const limit = publicPage(req.query.limit, 12, 50);
    const raw = req.query.keyword;
    const rawLocation = req.query.location;
    if (page === null || limit === null || (raw !== undefined && (typeof raw !== "string" || raw.length > 150)) || (rawLocation !== undefined && (typeof rawLocation !== "string" || rawLocation.length > 150))) {
      res.status(400).json({ success: false, message: "Bộ lọc công ty không hợp lệ." });
      return;
    }
    const keyword = typeof raw === "string" ? raw.trim() : "";
    const escaped = keyword.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    const location = typeof rawLocation === "string" ? rawLocation.trim() : "";
    const escapedLocation = location.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    const filter = {
      status: { $ne: "suspended" as const },
      ...(keyword ? { name: { $regex: escaped, $options: "i" } } : {}),
      ...(location ? { $or: [
        { address: { $regex: escapedLocation, $options: "i" } },
        { city: { $regex: escapedLocation, $options: "i" } },
      ] } : {}),
    };
    const [companies, total] = await Promise.all([
      Company.find(filter).select("name industry address city companySize logoUrl").sort({ name: 1, _id: 1 }).skip((page - 1) * limit).limit(limit).exec(),
      Company.countDocuments(filter),
    ]);
    const ids = companies.map(c => c._id);
    const [media, counts] = await Promise.all([
      CompanyMedia.find({ companyId: { $in: ids } }).select("companyId logoContentType coverContentType").exec(),
      Job.aggregate<{ _id: Types.ObjectId; count: number }>([
        { $match: { companyId: { $in: ids }, status: "published", applicationDeadline: { $gt: new Date() } } },
        { $group: { _id: "$companyId", count: { $sum: 1 } } },
      ]),
    ]);
    const mediaMap = new Map(media.map(m => [String(m.companyId), m]));
    const countMap = new Map(counts.map(c => [String(c._id), c.count]));
    res.json({ success: true, data: {
      companies: companies.map(c => ({ id: String(c._id), name: c.name, industry: c.industry, address: c.address, city: c.city ?? "", companySize: c.companySize, logoUrl: c.logoUrl ?? "", hasLogo: Boolean(mediaMap.get(String(c._id))?.logoContentType), hasCover: Boolean(mediaMap.get(String(c._id))?.coverContentType), jobCount: countMap.get(String(c._id)) ?? 0 })),
      pagination: { page, limit, total, totalPages: Math.ceil(total / limit) },
    }});
  } catch (error) {
    console.error("Public company directory:", error);
    res.status(500).json({ success: false, message: "Không tải được danh sách công ty." });
  }
});

// Xem hồ sơ theo ID công ty, kể cả khi không có tin tuyển dụng.
router.get("/public/company/:companyId", async (req: Request, res: Response): Promise<void> => {
  try {
    const id = req.params.companyId;
    const page = publicPage(req.query.page, 1, 100000);
    const limit = publicPage(req.query.limit, 20, 50);
    if (typeof id !== "string" || !isValidObjectId(id) || page === null || limit === null) {
      res.status(400).json({ success: false, message: "Mã công ty hoặc phân trang không hợp lệ." });
      return;
    }
    const company = await Company.findOne({ _id: new Types.ObjectId(id), status: { $ne: "suspended" } }).select("name industry description address website logoUrl companySize email phone city").exec();
    if (!company) {
      res.status(404).json({ success: false, message: "Công ty không còn hiển thị." });
      return;
    }
    const filter = { companyId: company._id, status: "published" as const, applicationDeadline: { $gt: new Date() } };
    const [media, jobs, total] = await Promise.all([
      CompanyMedia.findOne({ companyId: company._id }).select("logoContentType coverContentType").exec(),
      Job.find(filter).select("title location employmentType applicationDeadline salaryMin salaryMax salaryNegotiable").sort({ publishedAt: -1, _id: -1 }).skip((page - 1) * limit).limit(limit).exec(),
      Job.countDocuments(filter),
    ]);
    res.json({ success: true, data: {
      company: { id: String(company._id), name: company.name, industry: company.industry, description: company.description, address: company.address, website: company.website, companySize: company.companySize, email: company.email ?? "", phone: company.phone ?? "", city: company.city ?? "", logoUrl: company.logoUrl ?? "", hasLogo: Boolean(media?.logoContentType), hasCover: Boolean(media?.coverContentType) },
      jobs: jobs.map(j => ({ id: String(j._id), title: j.title, location: j.location, employmentType: j.employmentType, applicationDeadline: j.applicationDeadline, salaryMin: j.salaryMin ?? null, salaryMax: j.salaryMax ?? null, salaryNegotiable: j.salaryNegotiable ?? false })),
      jobsPagination: { page, limit, total, totalPages: Math.ceil(total / limit) },
    }});
  } catch (error) {
    console.error("Public company by id:", error);
    res.status(500).json({ success: false, message: "Không tải được công ty." });
  }
});

// Logo theo ID tin, dùng cho card công khai. Không chuyển hướng ra URL ngoài.
router.get("/public/job-logo/:jobId", async (req: Request, res: Response): Promise<void> => {
  try {
    const id = req.params.jobId;
    if (typeof id !== "string" || !isValidObjectId(id)) { res.status(400).end(); return; }
    const job = await Job.findOne({ _id: new Types.ObjectId(id), status: "published", applicationDeadline: { $gt: new Date() } }).select("companyId").exec();
    if (!job) { res.status(404).end(); return; }
    const [company, media] = await Promise.all([
      Company.exists({ _id: job.companyId, status: { $ne: "suspended" } }),
      CompanyMedia.findOne({ companyId: job.companyId }).select("logoContentType").exec(),
    ]);
    if (!company || !media?.logoContentType) { res.status(404).end(); return; }
    res.redirect(302, `/api/company-media/${String(job.companyId)}/logo`);
  } catch (error) { console.error("Public job logo:", error); res.status(500).end(); }
});

router.get(
  "/:companyId/:kind",
  async (req: Request, res: Response): Promise<void> => {
    try {
      const id = req.params.companyId;
      const kind = req.params.kind;

      if (
        typeof id !== "string" ||
        !isValidObjectId(id) ||
        !validKind(kind)
      ) {
        res.status(400).end();
        return;
      }

      const company = await Company.exists({
        _id: new Types.ObjectId(id),
        status: { $ne: "suspended" },
      });

      if (!company) {
        res.status(404).end();
        return;
      }

      const media = await CompanyMedia.findOne({
        companyId: new Types.ObjectId(id),
      })
        .select(
          "+logoData +coverData logoContentType coverContentType"
        )
        .exec();

      if (!media) {
        res.status(404).end();
        return;
      }

      const bytes: unknown = media.get(
        kind === "logo" ? "logoData" : "coverData"
      );

      const mime: unknown = media.get(
        kind === "logo"
          ? "logoContentType"
          : "coverContentType"
      );

      if (
        !Buffer.isBuffer(bytes) ||
        !validSignature(bytes, String(mime))
      ) {
        res.status(404).end();
        return;
      }

      res.setHeader("Content-Type", String(mime));

      res.setHeader(
        "Cache-Control",
        "public, max-age=60"
      );

      res.setHeader(
        "X-Content-Type-Options",
        "nosniff"
      );

      res.end(bytes);
    } catch (error) {
      console.error("Public company media:", error);
      res.status(500).end();
    }
  }
);

export default router;
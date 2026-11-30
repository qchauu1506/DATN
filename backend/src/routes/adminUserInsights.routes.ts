import { Router } from "express";
import { Types, isValidObjectId } from "mongoose";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";
import { User } from "../models/user.model";
import { UserAvatar } from "../models/userAvatar.model";
import { CandidateProfile } from "../models/candidateProfile.model";
import { Company } from "../models/company.model";
import { Job } from "../models/job.model";
import { JobApplication } from "../models/application.model";
import { CV } from "../models/cv.model";

// Route bổ sung cho Admin, không thay adminUser.routes.ts đang hoạt động.
// Đăng ký: app.use("/api/admin/user-insights", adminUserInsightsRoutes);
const router = Router();
router.use(authenticate, authorizeRoles("admin"));

type UserRow = {
  _id: Types.ObjectId;
  fullName?: string;
  email?: string;
  role?: string;
  status?: string;
  phone?: string;
  createdAt?: Date;
  updatedAt?: Date;
};

// Các trường hiển thị được; loại trừ thông tin xác thực, token,
// mã bí mật, thông tin file lưu trữ nội bộ và các trường hệ thống.
const candidateFields = [
  "fullName", "phone", "phoneNumber", "dateOfBirth", "birthDate",
  "gender", "address", "city", "province", "country", "location",
  "targetLocation", "headline", "summary", "bio", "about",
  "position", "currentPosition", "targetPosition", "jobTitle",
  "industry", "yearsOfExperience", "experienceYears", "skills",
  "education", "educations", "experience", "experiences",
  "workExperience", "workExperiences", "certifications", "languages",
  "projects", "portfolio", "portfolioUrl", "website", "linkedIn",
  "linkedin", "linkedinUrl", "github", "githubUrl", "expectedSalary",
  "salaryExpectation", "employmentType", "workplaceType", "careerObjective",
  "professionalProfile", "preferences", "socialLinks", "updatedAt",
  "createdAt",
] as const;

const companyFields = [
  "name", "description", "industry", "industryName", "companySize",
  "size", "website", "email", "phone", "address", "city",
  "province", "country", "location", "taxCode", "foundedYear",
  "status", "logoUrl", "coverUrl", "linkedinUrl", "facebookUrl",
  "benefits", "updatedAt", "createdAt",
] as const;

const restrictedKey =
  /^(?:_id|__v|userId|recruiterId|candidateId|companyId|cvId|fileId|cvSnapshotFileId|password|passwordHash|token|tokenVersion|refreshToken|accessToken|resetPasswordToken|verificationToken|secret|salt|hash)$/i;

function safeValue(value: unknown, depth = 0): unknown {
  if (value == null) return null;
  if (value instanceof Date) return value.toISOString();
  if (typeof value === "string" || typeof value === "number" || typeof value === "boolean") {
    return value;
  }
  if (depth >= 5) return null;
  if (Array.isArray(value)) {
    return value.slice(0, 100).map((item) => safeValue(item, depth + 1));
  }
  if (typeof value === "object") {
    const output: Record<string, unknown> = {};
    for (const [key, child] of Object.entries(value as Record<string, unknown>)) {
      if (restrictedKey.test(key) || /(?:password|token|secret|credential|privateKey)/i.test(key)) {
        continue;
      }
      const normalized = safeValue(child, depth + 1);
      if (normalized != null) output[key] = normalized;
    }
    return output;
  }
  return null;
}

function projectFields(
  document: Record<string, unknown> | null,
  allowed: readonly string[]
): Record<string, unknown> {
  if (!document) return {};
  const output: Record<string, unknown> = {};
  for (const field of allowed) {
    if (!Object.prototype.hasOwnProperty.call(document, field)) continue;
    const safe = safeValue(document[field]);
    if (safe != null) output[field] = safe;
  }
  return output;
}

// GET /api/admin/user-insights/summaries?ids=id1,id2,...
// Bổ sung ngày tạo tài khoản khi route danh sách Admin cũ chưa trả createdAt.
router.get("/summaries", async (req, res) => {
  try {
    const raw = typeof req.query.ids === "string" ? req.query.ids : "";
    const ids = [...new Set(raw.split(",").filter(Boolean))];
    if (ids.length < 1 || ids.length > 50 || ids.some((id) => !isValidObjectId(id))) {
      res.status(400).json({ success: false, message: "Danh sách mã tài khoản không hợp lệ." });
      return;
    }

    const users = await User.find({
      _id: { $in: ids.map((id) => new Types.ObjectId(id)) },
      role: { $in: ["candidate", "recruiter"] },
    })
      .select("_id createdAt updatedAt phone")
      .lean<Array<{ _id: Types.ObjectId; createdAt?: Date; updatedAt?: Date; phone?: string }>>()
      .exec();

    res.json({
      success: true,
      data: {
        summaries: users.map((user) => ({
          id: String(user._id),
          createdAt: user.createdAt ?? null,
          updatedAt: user.updatedAt ?? null,
          phone: user.phone ?? "",
        })),
      },
    });
  } catch (error) {
    console.error("Admin user summaries:", error);
    res.status(500).json({ success: false, message: "Không tải được ngày tạo tài khoản." });
  }
});

// GET /api/admin/user-insights/:id/avatar
// Chỉ Admin xem avatar của user bất kỳ; ảnh không được public.
router.get("/:id/avatar", async (req, res) => {
  try {
    const id = req.params.id;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "Mã tài khoản không hợp lệ." });
      return;
    }

    const userExists = await User.exists({
      _id: new Types.ObjectId(id),
      role: { $in: ["candidate", "recruiter"] },
    });
    if (!userExists) {
      res.status(404).json({ success: false, message: "Tài khoản không tồn tại." });
      return;
    }

    // KHÔNG dùng lean() với dữ liệu ảnh kiểu Buffer: một số phiên bản
    // Mongoose/MongoDB trả về BSON Binary thay vì Node.js Buffer.
    const avatar = await UserAvatar.findOne({
      userId: new Types.ObjectId(id),
    })
      .select("+data contentType")
      .exec();

    if (!avatar) {
      res.status(404).json({ success: false, message: "Chưa có ảnh đại diện." });
      return;
    }

    // Hydrated document thực hiện cast Buffer theo schema.
    // Dự phòng dữ liệu BSON Binary nếu driver/schema có thay đổi.
    const rawData: unknown = avatar.get("data");
    let imageBytes: Buffer | null = null;

    if (Buffer.isBuffer(rawData)) {
      imageBytes = rawData;
    } else if (rawData instanceof Uint8Array) {
      imageBytes = Buffer.from(rawData);
    } else if (rawData && typeof rawData === "object" && "buffer" in rawData) {
      const inner: unknown = (rawData as { buffer?: unknown }).buffer;
      if (Buffer.isBuffer(inner)) {
        imageBytes = inner;
      } else if (inner instanceof Uint8Array) {
        imageBytes = Buffer.from(inner);
      } else if (inner instanceof ArrayBuffer) {
        imageBytes = Buffer.from(inner);
      }
    }

    if (!imageBytes || imageBytes.length === 0) {
      // Nếu vẫn lỗi ở đây, cần kiểm tra schema UserAvatar và cách upload lưu data.
      console.error("Admin avatar: dữ liệu ảnh không hợp lệ", {
        userId: id,
        dataType: rawData == null ? "null" : typeof rawData,
        constructorName:
          rawData && typeof rawData === "object"
            ? rawData.constructor?.name
            : null,
      });
      res.status(500).json({ success: false, message: "Dữ liệu ảnh đại diện không hợp lệ." });
      return;
    }

    const contentType: unknown = avatar.get("contentType");
    const supportedTypes = ["image/png", "image/jpeg", "image/webp"];
    const mime = typeof contentType === "string" && supportedTypes.includes(contentType)
      ? contentType
      : "image/jpeg";

    res.setHeader("Content-Type", mime);
    res.setHeader("Cache-Control", "private, no-store");
    res.setHeader("X-Content-Type-Options", "nosniff");
    res.status(200).send(imageBytes);
  } catch (error) {
    console.error("Admin user avatar:", error);
    res.status(500).json({ success: false, message: "Không tải được ảnh đại diện." });
  }
});

// GET /api/admin/user-insights/:id
// Thông tin quản trị, hồ sơ vai trò và thống kê hoạt động.
router.get("/:id", async (req, res) => {
  try {
    const id = req.params.id;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "Mã tài khoản không hợp lệ." });
      return;
    }

    const objectId = new Types.ObjectId(id);
    const user = await User.findById(objectId)
      .select("fullName email role status phone createdAt updatedAt")
      .lean<UserRow>()
      .exec();

    if (!user || (user.role !== "candidate" && user.role !== "recruiter")) {
      res.status(404).json({ success: false, message: "Tài khoản không tồn tại." });
      return;
    }

    let profile: Record<string, unknown> = {};
    let company: Record<string, unknown> = {};
    const activity: Record<string, unknown> = {};

    if (user.role === "candidate") {
      const [candidateProfile, applicationCount, cvCount, recentApplications, recentCvs] = await Promise.all([
        CandidateProfile.findOne({ userId: objectId })
          .lean<Record<string, unknown>>()
          .exec(),
        JobApplication.countDocuments({ candidateId: objectId }).exec(),
        CV.countDocuments({ userId: objectId }).exec(),
        JobApplication.find({ candidateId: objectId })
          .sort({ createdAt: -1 })
          .limit(10)
          .select("jobTitleSnapshot companyNameSnapshot status createdAt")
          .lean<Array<{
            jobTitleSnapshot?: string;
            companyNameSnapshot?: string;
            status?: string;
            createdAt?: Date;
          }>>()
          .exec(),
        CV.find({ userId: objectId })
          .sort({ createdAt: -1 })
          .limit(10)
          .select("title originalFileName fileSize createdAt")
          .lean<Array<{
            title?: string;
            originalFileName?: string;
            fileSize?: number;
            createdAt?: Date;
          }>>()
          .exec(),
      ]);
      profile = projectFields(candidateProfile, candidateFields);
      activity.applications = applicationCount;
      activity.cvs = cvCount;
      activity.recentApplications = recentApplications.map((item) => ({
        jobTitle: item.jobTitleSnapshot ?? "",
        companyName: item.companyNameSnapshot ?? "",
        status: item.status ?? "",
        createdAt: item.createdAt ?? null,
      }));
      activity.recentCvs = recentCvs.map((item) => ({
        title: item.title ?? "",
        originalFileName: item.originalFileName ?? "",
        fileSize: item.fileSize ?? null,
        createdAt: item.createdAt ?? null,
      }));
    }

    if (user.role === "recruiter") {
      const [ownedCompany, jobsCount, recentJobs] = await Promise.all([
        Company.findOne({ recruiterId: objectId })
          .lean<Record<string, unknown>>()
          .exec(),
        Job.countDocuments({ recruiterId: objectId }).exec(),
        Job.find({ recruiterId: objectId })
          .sort({ createdAt: -1 })
          .limit(10)
          .select("title status createdAt")
          .lean<Array<{ title?: string; status?: string; createdAt?: Date }>>()
          .exec(),
      ]);
      company = projectFields(ownedCompany, companyFields);
      activity.jobs = jobsCount;
      activity.recentJobs = recentJobs.map((item) => ({
        title: item.title ?? "",
        status: item.status ?? "",
        createdAt: item.createdAt ?? null,
      }));
    }

    res.json({
      success: true,
      data: {
        user: {
          id: String(user._id),
          fullName: user.fullName ?? "",
          email: user.email ?? "",
          role: user.role ?? "",
          status: user.status ?? "",
          phone: user.phone ?? "",
          createdAt: user.createdAt ?? null,
          updatedAt: user.updatedAt ?? null,
        },
        profile,
        company,
        activity,
      },
    });
  } catch (error) {
    console.error("Admin user insights:", error);
    res.status(500).json({ success: false, message: "Không tải được thông tin chi tiết." });
  }
});

export default router;

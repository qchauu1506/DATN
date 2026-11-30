import { Router } from "express";
import { Types, isValidObjectId } from "mongoose";

import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { Company } from "../models/company.model";
import { InterviewTemplate, type IInterviewTemplate } from "../models/interviewTemplate.model";

const router = Router();
router.use(authenticate, authorizeRoles("recruiter"));

type CompanyRow = { _id: Types.ObjectId; name: string };
type TemplateRow = IInterviewTemplate & { _id: Types.ObjectId };

async function myCompany(recruiterId: string): Promise<CompanyRow | null> {
  return Company.findOne({ recruiterId: new Types.ObjectId(recruiterId) })
    .select("_id name")
    .lean<CompanyRow>()
    .exec();
}

function readField(value: unknown, label: string, maxLength: number): string {
  if (typeof value !== "string") {
    throw new Error(`${label} phải là chuỗi.`);
  }
  const result = value.trim();
  if (result.length < 1 || result.length > maxLength) {
    throw new Error(`${label} phải có từ 1 đến ${maxLength} ký tự.`);
  }
  return result;
}

function format(item: {
  _id: Types.ObjectId;
  name: string;
  subject: string;
  body: string;
  isDefault: boolean;
  createdAt?: Date;
  updatedAt?: Date;
}) {
  return {
    id: String(item._id),
    name: item.name,
    subject: item.subject,
    body: item.body,
    isDefault: item.isDefault,
    createdAt: item.createdAt,
    updatedAt: item.updatedAt,
  };
}

// GET /api/recruiter/interview-templates
router.get("/", async (req, res) => {
  try {
    const company = await myCompany(req.authUser!.id);
    if (!company) {
      res.status(404).json({ success: false, message: "Bạn chưa có hồ sơ công ty." });
      return;
    }

    const items = await InterviewTemplate.find({ companyId: company._id })
      .sort({ isDefault: -1, createdAt: -1 })
      .lean<TemplateRow[]>()
      .exec();

    res.json({ success: true, data: { templates: items.map(format) } });
  } catch (error) {
    console.error("List interview templates:", error);
    res.status(500).json({ success: false, message: "Không tải được mẫu thư." });
  }
});

// POST /api/recruiter/interview-templates
router.post("/", async (req, res) => {
  try {
    const company = await myCompany(req.authUser!.id);
    if (!company) {
      res.status(404).json({ success: false, message: "Bạn cần tạo hồ sơ công ty trước." });
      return;
    }

    let name: string;
    let subject: string;
    let body: string;
    try {
      name = readField(req.body?.name, "Tên mẫu", 100);
      subject = readField(req.body?.subject, "Tiêu đề thư", 200);
      body = readField(req.body?.body, "Nội dung thư", 6000);
    } catch (error) {
      res.status(400).json({ success: false, message: (error as Error).message });
      return;
    }

    const count = await InterviewTemplate.countDocuments({ companyId: company._id });
    if (count >= 30) {
      res.status(409).json({ success: false, message: "Mỗi công ty được lưu tối đa 30 mẫu." });
      return;
    }

    const makeDefault = count === 0 || req.body?.isDefault === true;
    if (makeDefault) {
      await InterviewTemplate.updateMany(
        { companyId: company._id },
        { $set: { isDefault: false } }
      ).exec();
    }

    const created = await InterviewTemplate.create({
      companyId: company._id, name, subject, body, isDefault: makeDefault,
    });

    res.status(201).json({ success: true, message: "Đã lưu mẫu thư.", data: { template: format(created) } });
  } catch (error) {
    console.error("Create interview template:", error);
    res.status(500).json({ success: false, message: "Không lưu được mẫu thư." });
  }
});

// PATCH /api/recruiter/interview-templates/:id
router.patch("/:id", async (req, res) => {
  try {
    const id = req.params.id;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "ID mẫu không hợp lệ." });
      return;
    }
    const company = await myCompany(req.authUser!.id);
    if (!company) {
      res.status(404).json({ success: false, message: "Không tìm thấy công ty." });
      return;
    }

    const patch: { name?: string; subject?: string; body?: string } = {};
    try {
      if (req.body?.name !== undefined) patch.name = readField(req.body.name, "Tên mẫu", 100);
      if (req.body?.subject !== undefined) patch.subject = readField(req.body.subject, "Tiêu đề thư", 200);
      if (req.body?.body !== undefined) patch.body = readField(req.body.body, "Nội dung thư", 6000);
    } catch (error) {
      res.status(400).json({ success: false, message: (error as Error).message });
      return;
    }
    if (Object.keys(patch).length === 0) {
      res.status(400).json({ success: false, message: "Không có nội dung cần cập nhật." });
      return;
    }

    const updated = await InterviewTemplate.findOneAndUpdate(
      { _id: id, companyId: company._id },
      { $set: patch },
      { new: true, runValidators: true }
    ).exec();
    if (!updated) {
      res.status(404).json({ success: false, message: "Không tìm thấy mẫu của công ty." });
      return;
    }

    res.json({ success: true, message: "Đã cập nhật mẫu thư.", data: { template: format(updated) } });
  } catch (error) {
    console.error("Update interview template:", error);
    res.status(500).json({ success: false, message: "Không cập nhật được mẫu." });
  }
});

// PATCH /api/recruiter/interview-templates/:id/default
router.patch("/:id/default", async (req, res) => {
  try {
    const id = req.params.id;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "ID mẫu không hợp lệ." });
      return;
    }
    const company = await myCompany(req.authUser!.id);
    if (!company) {
      res.status(404).json({ success: false, message: "Không tìm thấy công ty." });
      return;
    }
    const exists = await InterviewTemplate.exists({ _id: id, companyId: company._id });
    if (!exists) {
      res.status(404).json({ success: false, message: "Không tìm thấy mẫu của công ty." });
      return;
    }

    // Thao tác này chỉ dành cho một Recruiter thuộc công ty; nếu hỗ trợ
    // nhiều người cùng quản lý công ty, có thể đưa vào transaction.
    await InterviewTemplate.updateMany(
      { companyId: company._id },
      { $set: { isDefault: false } }
    ).exec();
    await InterviewTemplate.updateOne(
      { _id: id, companyId: company._id },
      { $set: { isDefault: true } }
    ).exec();

    res.json({ success: true, message: "Đã đặt làm mẫu mặc định." });
  } catch (error) {
    console.error("Default interview template:", error);
    res.status(500).json({ success: false, message: "Không đặt được mẫu mặc định." });
  }
});

// DELETE /api/recruiter/interview-templates/:id
router.delete("/:id", async (req, res) => {
  try {
    const id = req.params.id;
    if (typeof id !== "string" || !isValidObjectId(id)) {
      res.status(400).json({ success: false, message: "ID mẫu không hợp lệ." });
      return;
    }
    const company = await myCompany(req.authUser!.id);
    if (!company) {
      res.status(404).json({ success: false, message: "Không tìm thấy công ty." });
      return;
    }
    const deleted = await InterviewTemplate.findOneAndDelete({
      _id: id, companyId: company._id,
    }).exec();
    if (!deleted) {
      res.status(404).json({ success: false, message: "Không tìm thấy mẫu của công ty." });
      return;
    }

    if (deleted.isDefault) {
      const next = await InterviewTemplate.findOne({ companyId: company._id })
        .sort({ createdAt: -1 }).exec();
      if (next) {
        next.isDefault = true;
        await next.save();
      }
    }
    res.json({ success: true, message: "Đã xóa mẫu thư." });
  } catch (error) {
    console.error("Delete interview template:", error);
    res.status(500).json({ success: false, message: "Không xóa được mẫu." });
  }
});

export default router;

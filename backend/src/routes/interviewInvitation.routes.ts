import { createHash } from "node:crypto";
import { Router } from "express";
import { Types, isValidObjectId } from "mongoose";

import { authenticate, authorizeRoles } from "../middlewares/auth.middleware";
import { Company } from "../models/company.model";
import { User } from "../models/user.model";
import { JobApplication } from "../models/application.model";
import { InterviewTemplate } from "../models/interviewTemplate.model";
import { InterviewInvitation } from "../models/interviewInvitation.model";

const router = Router();
router.use(authenticate);

type CompanyRow = { _id: Types.ObjectId; name: string };
type InterviewFields = {
  status?: string;
  scheduledAt?: Date | string;
  updatedAt?: Date | string;
  durationMinutes?: number;
  mode?: string;
  meetingUrl?: string;
  address?: string;
  note?: string;
};
type ApplicationRow = {
  _id: Types.ObjectId;
  companyId: Types.ObjectId;
  candidateId: Types.ObjectId;
  jobTitleSnapshot: string;
  companyNameSnapshot: string;
  status: string;
  contactSnapshot?: { fullName?: string } | null;
  interview?: InterviewFields | null;
};

async function getMyCompany(recruiterId: string): Promise<CompanyRow | null> {
  return Company.findOne({ recruiterId: new Types.ObjectId(recruiterId) })
    .select("_id name")
    .lean<CompanyRow>()
    .exec();
}

function scheduleKey(interview: InterviewFields | null | undefined): string | null {
  if (!interview?.scheduledAt) return null;
  const when = new Date(interview.scheduledAt);
  if (Number.isNaN(when.getTime())) return null;
  const raw = JSON.stringify({
    scheduledAt: when.toISOString(),
    updatedAt: interview.updatedAt
      ? new Date(interview.updatedAt).toISOString()
      : null,
    durationMinutes: interview.durationMinutes ?? null,
    mode: interview.mode ?? "",
    meetingUrl: interview.meetingUrl ?? "",
    address: interview.address ?? "",
    note: interview.note ?? "",
  });
  return createHash("sha256").update(raw).digest("hex");
}

function parseFutureSchedule(body: Record<string, unknown>): InterviewFields | null {
  const dateValue = body.scheduledAt;
  const time = typeof dateValue === "string" ? new Date(dateValue) : null;
  const duration = body.durationMinutes;
  const mode = body.mode;
  const meetingUrl = typeof body.meetingUrl === "string" ? body.meetingUrl.trim() : "";
  const address = typeof body.address === "string" ? body.address.trim() : "";
  const note = typeof body.note === "string" ? body.note.trim() : "";

  if (!time || Number.isNaN(time.getTime()) || time.getTime() <= Date.now()) return null;
  if (typeof duration !== "number" || !Number.isSafeInteger(duration) || duration < 15 || duration > 480) return null;
  if (mode !== "online" && mode !== "onsite") return null;
  if (note.length > 1000) return null;
  if (mode === "online") {
    try {
      const uri = new URL(meetingUrl);
      if (uri.protocol !== "https:") return null;
    } catch { return null; }
  }
  if (mode === "onsite" && (address.length < 5 || address.length > 300)) return null;

  return { scheduledAt: time, durationMinutes: duration, mode, meetingUrl, address, note };
}

async function renderTemplate(
  templateId: string,
  company: CompanyRow,
  app: ApplicationRow,
  schedule: InterviewFields
): Promise<{ subject: string; body: string } | null> {
  const template = await InterviewTemplate.findOne({
    _id: new Types.ObjectId(templateId), companyId: company._id,
  }).select("subject body").lean<{ subject: string; body: string }>().exec();
  if (!template) return null;

  let candidateName = app.contactSnapshot?.fullName?.trim() ?? "";
  if (!candidateName) {
    const user = await User.findById(app.candidateId)
      .select("fullName").lean<{ fullName: string }>().exec();
    candidateName = user?.fullName ?? "Ứng viên";
  }

  const at = new Date(schedule.scheduledAt!);
  const date = new Intl.DateTimeFormat("vi-VN", {
    timeZone: "Asia/Ho_Chi_Minh", day: "2-digit", month: "2-digit", year: "numeric",
  }).format(at);
  const time = new Intl.DateTimeFormat("vi-VN", {
    timeZone: "Asia/Ho_Chi_Minh", hour: "2-digit", minute: "2-digit", hourCycle: "h23",
  }).format(at);

  const variables: Record<string, string> = {
    candidateName,
    companyName: company.name || app.companyNameSnapshot,
    jobTitle: app.jobTitleSnapshot,
    interviewDate: date,
    interviewTime: time,
    interviewMode: schedule.mode === "online" ? "Trực tuyến" : "Trực tiếp",
    interviewLocation: schedule.mode === "online"
      ? (schedule.meetingUrl ?? "")
      : (schedule.address ?? ""),
    duration: `${schedule.durationMinutes ?? 60} phút`,
    note: schedule.note ?? "",
  };

  const render = (source: string) => source.replace(/\{\{\s*(\w+)\s*\}\}/g, (raw, name: string) =>
    Object.prototype.hasOwnProperty.call(variables, name) ? variables[name] : raw
  );
  return { subject: render(template.subject), body: render(template.body) };
}

async function ownedApplication(
  applicationId: string,
  recruiterId: string
): Promise<{ company: CompanyRow; app: ApplicationRow } | null> {
  if (!isValidObjectId(applicationId)) return null;
  const company = await getMyCompany(recruiterId);
  if (!company) return null;
  const app = await JobApplication.findOne({
    _id: new Types.ObjectId(applicationId), companyId: company._id,
  })
    .select("_id companyId candidateId status jobTitleSnapshot companyNameSnapshot contactSnapshot interview")
    .lean<ApplicationRow>()
    .exec();
  return app ? { company, app } : null;
}

// POST /api/interview-invitations/preview
// Xem trước trước khi đặt lịch; không lưu bất kỳ dữ liệu nào.
router.post("/preview", authorizeRoles("recruiter"), async (req, res) => {
  try {
    const applicationId = req.body?.applicationId;
    const templateId = req.body?.templateId;
    if (typeof applicationId !== "string" || !isValidObjectId(applicationId) ||
        typeof templateId !== "string" || !isValidObjectId(templateId)) {
      res.status(400).json({ success: false, message: "ID đơn hoặc ID mẫu không hợp lệ." });
      return;
    }
    const owned = await ownedApplication(applicationId, req.authUser!.id);
    if (!owned) {
      res.status(404).json({ success: false, message: "Không tìm thấy đơn thuộc công ty." });
      return;
    }
    if (!["shortlisted", "interviewing"].includes(owned.app.status)) {
      res.status(409).json({ success: false, message: "Đơn không ở giai đoạn đặt lịch." });
      return;
    }

    const schedule = parseFutureSchedule(req.body as Record<string, unknown>);
    if (!schedule) {
      res.status(400).json({ success: false, message: "Ngày giờ, hình thức hoặc địa điểm phỏng vấn không hợp lệ." });
      return;
    }
    const text = await renderTemplate(templateId, owned.company, owned.app, schedule);
    if (!text) {
      res.status(404).json({ success: false, message: "Không tìm thấy mẫu thư của công ty." });
      return;
    }
    res.json({ success: true, data: { subject: text.subject, body: text.body } });
  } catch (error) {
    console.error("Preview interview invitation:", error);
    res.status(500).json({ success: false, message: "Không tạo được bản xem trước thư." });
  }
});

// POST /api/interview-invitations/send
// Ghi thư vào hộp thư mời trong ứng dụng, KHÔNG gửi email/SMTP.
// Chỉ gọi SAU KHI lịch đã được lưu thành công bằng /api/interviews/recruiter.
router.post("/send", authorizeRoles("recruiter"), async (req, res) => {
  try {
    const applicationId = req.body?.applicationId;
    const templateId = req.body?.templateId;
    if (typeof applicationId !== "string" || !isValidObjectId(applicationId) ||
        typeof templateId !== "string" || !isValidObjectId(templateId)) {
      res.status(400).json({ success: false, message: "ID đơn hoặc ID mẫu không hợp lệ." });
      return;
    }
    const owned = await ownedApplication(applicationId, req.authUser!.id);
    if (!owned) {
      res.status(404).json({ success: false, message: "Không tìm thấy đơn thuộc công ty." });
      return;
    }
    if (owned.app.status !== "interviewing" || owned.app.interview?.status !== "scheduled") {
      res.status(409).json({ success: false, message: "Chưa có lịch phỏng vấn đang hiệu lực." });
      return;
    }
    const key = scheduleKey(owned.app.interview);
    if (!key) {
      res.status(409).json({ success: false, message: "Không xác định được phiên bản lịch." });
      return;
    }

    // Gửi lại cùng một lịch là thao tác idempotent; không sửa bản sao đã gửi.
    const existing = await InterviewInvitation.findOne({
      applicationId: owned.app._id, scheduleKey: key,
    }).exec();
    if (existing) {
      res.json({ success: true, message: "Lời mời của lịch này đã được lưu trước đó.", data: {
        id: String(existing._id), subject: existing.subject, body: existing.body,
      } });
      return;
    }

    const rendered = await renderTemplate(templateId, owned.company, owned.app, owned.app.interview);
    if (!rendered) {
      res.status(404).json({ success: false, message: "Mẫu thư không còn thuộc công ty." });
      return;
    }

    let subject = rendered.subject;
    let body = rendered.body;
    // Recruiter được sửa nội dung cho MỘT lần gửi sau khi xem trước.
    if (req.body?.subjectOverride !== undefined) {
      if (typeof req.body.subjectOverride !== "string") {
        res.status(400).json({ success: false, message: "Tiêu đề thư không hợp lệ." });
        return;
      }
      subject = req.body.subjectOverride.trim();
    }
    if (req.body?.bodyOverride !== undefined) {
      if (typeof req.body.bodyOverride !== "string") {
        res.status(400).json({ success: false, message: "Nội dung thư không hợp lệ." });
        return;
      }
      body = req.body.bodyOverride.trim();
    }
    if (!subject || subject.length > 200 || !body || body.length > 6000) {
      res.status(400).json({ success: false, message: "Tiêu đề hoặc nội dung thư trống/quá dài." });
      return;
    }

    const sent = await InterviewInvitation.create({
      applicationId: owned.app._id,
      companyId: owned.company._id,
      candidateId: owned.app.candidateId,
      templateId: new Types.ObjectId(templateId),
      scheduleKey: key,
      subject,
      body,
      sentAt: new Date(),
    });

    res.status(201).json({ success: true, message: "Đã gửi lời mời trong Salio.", data: {
      id: String(sent._id), subject: sent.subject, body: sent.body,
    } });
  } catch (error) {
    console.error("Send interview invitation:", error);
    res.status(500).json({ success: false, message: "Không lưu được lời mời. Nếu lịch đã tạo, hãy thử gửi lại thư." });
  }
});

// GET /api/interview-invitations/:applicationId
// Candidate đọc đúng đơn của mình; Recruiter đọc đúng công ty của mình.
router.get("/:applicationId", async (req, res) => {
  try {
    const applicationId = req.params.applicationId;
    if (typeof applicationId !== "string" || !isValidObjectId(applicationId)) {
      res.status(400).json({ success: false, message: "ID đơn không hợp lệ." });
      return;
    }
    const role = req.authUser!.role;
    let app: ApplicationRow | null = null;

    if (role === "candidate") {
      app = await JobApplication.findOne({
        _id: new Types.ObjectId(applicationId),
        candidateId: new Types.ObjectId(req.authUser!.id),
      })
        .select("_id companyId candidateId status interview")
        .lean<ApplicationRow>().exec();
    } else if (role === "recruiter") {
      const owned = await ownedApplication(applicationId, req.authUser!.id);
      app = owned?.app ?? null;
    } else {
      res.status(403).json({ success: false, message: "Không có quyền đọc thư mời." });
      return;
    }

    if (!app) {
      res.status(404).json({ success: false, message: "Không tìm thấy đơn thuộc tài khoản." });
      return;
    }

    const invitations = await InterviewInvitation.find({ applicationId: app._id })
      .sort({ sentAt: -1, _id: -1 })
      .limit(1)
      .lean()
      .exec();
    const latest = invitations[0];
    const currentKey = scheduleKey(app.interview);

    res.json({
      success: true,
      data: {
        invitation: latest ? {
          id: String(latest._id), subject: latest.subject, body: latest.body,
          sentAt: latest.sentAt,
          isCurrent: app.interview?.status === "scheduled" &&
            currentKey !== null && latest.scheduleKey === currentKey,
        } : null,
      },
    });
  } catch (error) {
    console.error("Get interview invitation:", error);
    res.status(500).json({ success: false, message: "Không tải được thư mời." });
  }
});

export default router;

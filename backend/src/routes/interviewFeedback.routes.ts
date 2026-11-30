
import { createHash } from "node:crypto";
import { Router } from "express";
import { Types, isValidObjectId } from "mongoose";

import {
  authenticate,
  authorizeRoles,
} from "../middlewares/auth.middleware";

import { JobApplication } from
  "../models/application.model";

import { Job } from "../models/job.model";

import {
  InterviewFeedback,
  type IInterviewFeedback,
} from "../models/interviewFeedback.model";

const router = Router();

router.use(authenticate);

// ======================================
// TYPES
// ======================================

type InterviewInfo = {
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
  candidateId: Types.ObjectId;
  status: string;
  interview?: InterviewInfo | null;
};

type FeedbackRow = IInterviewFeedback & {
  _id: Types.ObjectId;
};

// ======================================
// HÀM HỖ TRỢ
// ======================================

function getScheduleDate(
  app: ApplicationRow
): Date | null {
  const value = app.interview?.scheduledAt;

  if (!value) return null;

  const date = new Date(value);

  return Number.isNaN(date.getTime())
    ? null
    : date;
}

// Khóa nhận dạng phiên bản lịch.
// Khi Recruiter đổi lịch, khóa sẽ khác.
// Phản hồi cũ không còn được xem là
// xác nhận cho lịch mới.
function getScheduleKey(
  app: ApplicationRow
): string | null {
  const interview = app.interview;
  const scheduledAt = getScheduleDate(app);

  if (
    !interview ||
    interview.status !== "scheduled" ||
    !scheduledAt
  ) {
    return null;
  }

  const raw = JSON.stringify({
    scheduledAt: scheduledAt.toISOString(),
    updatedAt: interview.updatedAt
      ? new Date(interview.updatedAt).toISOString()
      : null,
    durationMinutes:
      interview.durationMinutes ?? null,
    mode: interview.mode ?? "",
    meetingUrl: interview.meetingUrl ?? "",
    address: interview.address ?? "",
    note: interview.note ?? "",
  });

  return createHash("sha256")
    .update(raw)
    .digest("hex");
}

function canRespond(app: ApplicationRow): boolean {
  const date = getScheduleDate(app);

  return (
    app.status === "interviewing" &&
    app.interview?.status === "scheduled" &&
    date !== null &&
    date.getTime() > Date.now()
  );
}

function formatFeedback(
  app: ApplicationRow,
  feedback: FeedbackRow | null
) {
  const key = getScheduleKey(app);

  if (!key || !canRespond(app)) {
    return {
      applicationId: String(app._id),
      status: "unavailable",
      reason: "",
      proposedTimes: [],
      respondedAt: null,
    };
  }

  if (!feedback || feedback.scheduleKey !== key) {
    return {
      applicationId: String(app._id),
      status: "pending",
      reason: "",
      proposedTimes: [],
      respondedAt: null,
    };
  }

  return {
    applicationId: String(app._id),
    status: feedback.status,
    reason: feedback.reason,
    proposedTimes: feedback.proposedTimes,
    respondedAt: feedback.respondedAt,
  };
}

async function findCandidateApplication(
  applicationId: string,
  candidateId: string
): Promise<ApplicationRow | null> {
  return JobApplication.findOne({
    _id: new Types.ObjectId(applicationId),
    candidateId: new Types.ObjectId(candidateId),
  })
    .select("_id candidateId status interview")
    .lean<ApplicationRow>()
    .exec();
}

// ======================================
// 1. RECRUITER XEM CÁC PHẢN HỒI
// GET /api/interview-feedback/recruiter
// ======================================

router.get(
  "/recruiter",
  authorizeRoles("recruiter"),
  async (req, res) => {
    try {
      const recruiterId = req.authUser!.id;

      const jobs = await Job.find({
        recruiterId: new Types.ObjectId(recruiterId),
      })
        .select("_id")
        .lean<Array<{ _id: Types.ObjectId }>>()
        .exec();

      const applications = await JobApplication.find({
        jobId: { $in: jobs.map((job) => job._id) },
        "interview.status": "scheduled",
      })
        .select("_id candidateId status interview")
        .lean<ApplicationRow[]>()
        .exec();

      const feedbacks = await InterviewFeedback.find({
        applicationId: {
          $in: applications.map((app) => app._id),
        },
      })
        .lean<FeedbackRow[]>()
        .exec();

      const feedbackMap = new Map(
        feedbacks.map((item) => [
          String(item.applicationId),
          item,
        ])
      );

      const items = applications.map((app) =>
        formatFeedback(
          app,
          feedbackMap.get(String(app._id)) ?? null
        )
      );

      res.json({
        success: true,
        data: {
          feedbacks: items,
        },
      });
    } catch (error) {
      console.error(
        "List recruiter interview feedback error:",
        error
      );

      res.status(500).json({
        success: false,
        message: "Không tải được phản hồi phỏng vấn.",
      });
    }
  }
);

// ======================================
// 2. CANDIDATE XEM PHẢN HỒI CỦA MÌNH
// GET /api/interview-feedback/:applicationId
// ======================================

router.get(
  "/:applicationId",
  authorizeRoles("candidate"),
  async (req, res) => {
    try {
      const applicationId = req.params.applicationId;

      if (
        typeof applicationId !== "string" ||
        !isValidObjectId(applicationId)
      ) {
        res.status(400).json({
          success: false,
          message: "Mã đơn không hợp lệ.",
        });
        return;
      }

      const application =
        await findCandidateApplication(
          applicationId,
          req.authUser!.id
        );

      if (!application) {
        res.status(404).json({
          success: false,
          message: "Không tìm thấy đơn ứng tuyển.",
        });
        return;
      }

      const feedback =
        await InterviewFeedback.findOne({
          applicationId: application._id,
          candidateId: application.candidateId,
        })
          .lean<FeedbackRow>()
          .exec();

      res.json({
        success: true,
        data: formatFeedback(application, feedback),
      });
    } catch (error) {
      console.error(
        "Get candidate interview feedback error:",
        error
      );

      res.status(500).json({
        success: false,
        message: "Không tải được phản hồi lịch.",
      });
    }
  }
);

// ======================================
// 3. CANDIDATE GỬI PHẢN HỒI
// POST /api/interview-feedback/:applicationId
//
// action: "confirm" | "request_reschedule"
// ======================================

router.post(
  "/:applicationId",
  authorizeRoles("candidate"),
  async (req, res) => {
    try {
      const applicationId = req.params.applicationId;

      if (
        typeof applicationId !== "string" ||
        !isValidObjectId(applicationId)
      ) {
        res.status(400).json({
          success: false,
          message: "Mã đơn không hợp lệ.",
        });
        return;
      }

      const action: unknown = req.body?.action;

      if (
        action !== "confirm" &&
        action !== "request_reschedule"
      ) {
        res.status(400).json({
          success: false,
          message: "Hành động phản hồi không hợp lệ.",
        });
        return;
      }

      const application =
        await findCandidateApplication(
          applicationId,
          req.authUser!.id
        );

      if (!application) {
        res.status(404).json({
          success: false,
          message: "Không tìm thấy đơn ứng tuyển.",
        });
        return;
      }

      if (!canRespond(application)) {
        res.status(409).json({
          success: false,
          message:
            "Lịch đã kết thúc, bị hủy "
              + "hoặc không còn nhận phản hồi.",
        });
        return;
      }

      const scheduleKey = getScheduleKey(application);

      if (!scheduleKey) {
        res.status(409).json({
          success: false,
          message: "Không xác định được lịch hiện tại.",
        });
        return;
      }

      let reason = "";
      let proposedTimes: Date[] = [];

      // ======================================
      // KIỂM TRA YÊU CẦU ĐỔI LỊCH
      // ======================================

      if (action === "request_reschedule") {
        if (typeof req.body?.reason !== "string") {
          res.status(400).json({
            success: false,
            message: "Vui lòng nhập lý do đổi lịch.",
          });
          return;
        }

        reason = req.body.reason.trim();

        if (reason.length < 10 || reason.length > 1000) {
          res.status(400).json({
            success: false,
            message:
              "Lý do cần từ 10 đến 1000 ký tự.",
          });
          return;
        }

        const rawTimes: unknown = req.body.proposedTimes;

        if (
          !Array.isArray(rawTimes) ||
          rawTimes.length < 1 ||
          rawTimes.length > 2 ||
          !rawTimes.every(
            (value) => typeof value === "string"
          )
        ) {
          res.status(400).json({
            success: false,
            message:
              "Vui lòng đề xuất 1 hoặc 2 thời điểm.",
          });
          return;
        }

        proposedTimes = rawTimes.map(
          (value: string) => new Date(value)
        );

        const now = Date.now();

        if (
          proposedTimes.some(
            (date) =>
              Number.isNaN(date.getTime()) ||
              date.getTime() <= now
          )
        ) {
          res.status(400).json({
            success: false,
            message:
              "Thời gian đề xuất phải ở tương lai.",
          });
          return;
        }

        const uniqueTimes = new Set(
          proposedTimes.map((date) => date.getTime())
        );

        if (uniqueTimes.size !== proposedTimes.length) {
          res.status(400).json({
            success: false,
            message:
              "Các thời gian đề xuất không được trùng nhau.",
          });
          return;
        }
      }

      // ======================================
      // LƯU PHẢN HỒI
      // ======================================

      const status =
        action === "confirm"
          ? "confirmed"
          : "reschedule_requested";

      await InterviewFeedback.findOneAndUpdate(
        {
          applicationId: application._id,
        },
        {
          $set: {
            candidateId: application.candidateId,
            scheduleKey,
            status,
            reason,
            proposedTimes,
            respondedAt: new Date(),
          },
        },
        {
          upsert: true,
          new: true,
          runValidators: true,
          setDefaultsOnInsert: true,
        }
      ).exec();

      res.json({
        success: true,
        message:
          action === "confirm"
            ? "Đã xác nhận tham gia phỏng vấn."
            : "Đã gửi yêu cầu đổi lịch.",
        data: {
          applicationId,
          status,
        },
      });
    } catch (error) {
      console.error(
        "Respond interview error:",
        error
      );

      res.status(500).json({
        success: false,
        message: "Không lưu được phản hồi phỏng vấn.",
      });
    }
  }
);

export default router;

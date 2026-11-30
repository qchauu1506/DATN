
import { Router } from "express";
import { Types, isValidObjectId, type QueryFilter } from "mongoose";

import { authenticate, authorizeRoles } from
  "../middlewares/auth.middleware";

import { Job } from "../models/job.model";
import {
  JobApplication,
  APPLICATION_STATUSES,
  type IApplication,
  type ApplicationStatus,
} from "../models/application.model";

import { User } from "../models/user.model";
import { getCVBucket } from "../services/cv.service";

// ======================================
// KIỂU DỮ LIỆU
// ======================================

// Dùng với lean() để TypeScript nhận diện đầy đủ
// các trường của đơn ứng tuyển.
type ApplicationRow = IApplication & {
  _id: Types.ObjectId;
};

const router = Router();

// ======================================
// XÁC THỰC VÀ PHÂN QUYỀN
// ======================================

// Chỉ Recruiter đã đăng nhập được truy cập.
router.use(authenticate);
router.use(authorizeRoles("recruiter"));

// Những trạng thái sơ tuyển được phép chuyển đổi.
const transitions: Record<string, string[]> = {
  submitted: ["reviewing", "shortlisted", "rejected"],
  reviewing: ["shortlisted", "rejected"],
  shortlisted: ["rejected"],
};

// ======================================
// HÀM HỖ TRỢ
// ======================================

// Kiểm tra tham số phân trang.
const parsePositiveInt = (
  value: unknown,
  fallback: number,
  max: number
): number => {
  const number = Number(value);

  if (!Number.isSafeInteger(number) || number < 1) {
    return fallback;
  }

  return Math.min(number, max);
};

// Lấy danh sách ID tin tuyển dụng của Recruiter.
// Không cho Recruiter truy cập đơn của người khác.
const getOwnedJobIds = async (
  recruiterId: string
): Promise<Types.ObjectId[]> => {
  const jobs = await Job.find({
    recruiterId: new Types.ObjectId(recruiterId),
  })
    .select("_id")
    .lean<Array<{ _id: Types.ObjectId }>>()
    .exec();

  return jobs.map((job) => job._id);
};

// ======================================
// 1. DANH SÁCH HỒ SƠ ỨNG TUYỂN
// GET /api/recruiter/applicant-management
// ======================================

router.get("/", async (req, res) => {
  try {
    const recruiterId = req.authUser!.id;

    const page = parsePositiveInt(
      req.query.page,
      1,
      100000
    );

    const limit = parsePositiveInt(
      req.query.limit,
      20,
      100
    );

    // Lọc theo tin tuyển dụng.
    const jobId =
      typeof req.query.jobId === "string"
        ? req.query.jobId
        : "";

    // Lọc theo trạng thái ứng tuyển.
    const status =
      typeof req.query.status === "string"
        ? req.query.status
        : "";

    // ======================================
    // KIỂM TRA JOB ID
    // ======================================

    if (jobId && !isValidObjectId(jobId)) {
      res.status(400).json({
        success: false,
        message: "Mã tin tuyển dụng không hợp lệ.",
      });
      return;
    }

    // ======================================
    // KIỂM TRA STATUS
    // ======================================

    // Quan trọng:
    // Không dùng trực tiếp string trong filter.
    // ApplicationStatus là kiểu union của model.
    // Cách này sửa lỗi TS2769.

    const selectedStatus: ApplicationStatus | undefined =
      APPLICATION_STATUSES.find(
        (item) => item === status
      );

    if (status && !selectedStatus) {
      res.status(400).json({
        success: false,
        message: "Trạng thái lọc không hợp lệ.",
      });
      return;
    }

    // ======================================
    // KIỂM TRA QUYỀN SỞ HỮU JOB
    // ======================================

    const ownedJobIds = await getOwnedJobIds(
      recruiterId
    );

    if (jobId) {
      const ownsJob = ownedJobIds.some(
        (id) => String(id) === jobId
      );

      if (!ownsJob) {
        res.status(404).json({
          success: false,
          message: "Không tìm thấy tin thuộc công ty bạn.",
        });
        return;
      }
    }

    // ======================================
    // TẠO BỘ LỌC MONGOOSE
    // ======================================

    // Khai báo kiểu QueryFilter<IApplication>
    // để TypeScript không suy luận status
    // thành string | undefined.

    const filter: QueryFilter<IApplication> = {
      jobId: jobId
        ? new Types.ObjectId(jobId)
        : { $in: ownedJobIds },
    };

    if (selectedStatus) {
      filter.status = selectedStatus;
    }

    // ======================================
    // TRUY VẤN DANH SÁCH ĐƠN
    // ======================================

    // lean<ApplicationRow[]> giúp TypeScript
    // nhận diện candidateId, jobId,
    // contactSnapshot, statusHistory...
    // và tránh lỗi TS2339.

    const [applications, total] = await Promise.all([
      JobApplication.find(filter)
        .sort({ createdAt: -1, _id: -1 })
        .skip((page - 1) * limit)
        .limit(limit)
        .lean<ApplicationRow[]>()
        .exec(),

      JobApplication.countDocuments(filter).exec(),
    ]);

    // ======================================
    // LẤY THÔNG TIN CANDIDATE
    // ======================================

    const candidateIds = applications.map(
      (app) => app.candidateId
    );

    const users = await User.find({
      _id: { $in: candidateIds },
    })
      .select("fullName email")
      .lean<Array<{
        _id: Types.ObjectId;
        fullName: string;
        email: string;
      }>>()
      .exec();

    // Chuyển danh sách User thành Map.
    const userMap = new Map(
      users.map((user) => [
        String(user._id),
        {
          fullName: user.fullName,
          email: user.email,
        },
      ])
    );

    // ======================================
    // ĐỊNH DẠNG DỮ LIỆU TRẢ VỀ
    // ======================================

    const items = applications.map((app) => {
      const user = userMap.get(
        String(app.candidateId)
      );

      return {
        id: String(app._id),

        candidateId: String(app.candidateId),
        jobId: String(app.jobId),

        // Tin tuyển dụng tại thời điểm ứng tuyển.
        jobTitle: app.jobTitleSnapshot,

        // Ưu tiên thông tin ứng viên đã nhập
        // khi nộp đơn thay vì thông tin hiện tại.
        candidateName:
          app.contactSnapshot?.fullName ||
          user?.fullName ||
          "Ứng viên",

        email:
          app.contactSnapshot?.email ||
          user?.email ||
          "",

        phone:
          app.contactSnapshot?.phone ?? "",

        targetLocation:
          app.contactSnapshot?.targetLocation ?? "",

        // Thông tin CV tại thời điểm ứng tuyển.
        cvTitle: app.cvTitleSnapshot,
        cvFileName: app.cvFileNameSnapshot,
        cvFileSize: app.cvSizeSnapshot,

        // Thư giới thiệu.
        coverLetter: app.coverLetter,

        // Trạng thái đơn.
        status: app.status,
        statusUpdatedAt: app.statusUpdatedAt,

        // Ngày ứng tuyển.
        createdAt: app.createdAt,

        // Lịch sử thay đổi trạng thái.
        statusHistory: app.statusHistory.map(
          (history) => ({
            status: history.status,
            actorRole: history.actorRole,
            changedAt: history.changedAt,
          })
        ),

        // Thông tin phỏng vấn nếu có.
        interview: app.interview ?? null,
      };
    });

    // ======================================
    // TRẢ DỮ LIỆU
    // ======================================

    res.json({
      success: true,
      data: {
        applications: items,

        pagination: {
          page,
          limit,
          total,
          totalPages: Math.ceil(total / limit),
        },
      },
    });
  } catch (error) {
    console.error(
      "Recruiter list applications error:",
      error
    );

    res.status(500).json({
      success: false,
      message: "Không tải được hồ sơ ứng tuyển.",
    });
  }
});

// ======================================
// 2. CẬP NHẬT TRẠNG THÁI SƠ TUYỂN
// PATCH /:applicationId/status
// ======================================

router.patch(
  "/:applicationId/status",
  async (req, res) => {
    try {
      const recruiterId = req.authUser!.id;
      const applicationId = req.params.applicationId;

      // ======================================
      // KIỂM TRA APPLICATION ID
      // ======================================

      if (
        typeof applicationId !== "string" ||
        !isValidObjectId(applicationId)
      ) {
        res.status(400).json({
          success: false,
          message: "Mã đơn ứng tuyển không hợp lệ.",
        });
        return;
      }

      // ======================================
      // KIỂM TRA TRẠNG THÁI MỚI
      // ======================================

      const nextStatus = req.body?.status;

      if (
        typeof nextStatus !== "string" ||
        ![
          "reviewing",
          "shortlisted",
          "rejected",
        ].includes(nextStatus)
      ) {
        res.status(400).json({
          success: false,
          message:
            "Chỉ hỗ trợ xem xét, sơ tuyển "
              + "và từ chối ở màn hình này.",
        });
        return;
      }

      // ======================================
      // KIỂM TRA QUYỀN RECRUITER
      // ======================================

      const ownedJobIds = await getOwnedJobIds(
        recruiterId
      );

      const application = await JobApplication.findOne({
        _id: applicationId,
        jobId: { $in: ownedJobIds },
      })
        .select("status")
        .lean<{
          status: IApplication["status"];
        }>()
        .exec();

      if (!application) {
        res.status(404).json({
          success: false,
          message: "Không tìm thấy đơn ứng tuyển.",
        });
        return;
      }

      // ======================================
      // KIỂM TRA CHUYỂN TRẠNG THÁI
      // ======================================

      const allowed =
        transitions[application.status] ?? [];

      if (!allowed.includes(nextStatus)) {
        res.status(409).json({
          success: false,
          message:
            "Không thể thay đổi từ trạng thái "
              + application.status
              + " sang "
              + nextStatus,
        });
        return;
      }

      const now = new Date();

      // ======================================
      // CẬP NHẬT CÓ ĐIỀU KIỆN
      // ======================================

      // Kiểm tra lại status hiện tại để tránh
      // trường hợp Candidate vừa rút đơn.
      //
      // Nếu status thay đổi giữa hai truy vấn,
      // MongoDB sẽ không cập nhật đơn đó.

      const updated =
        await JobApplication.findOneAndUpdate(
          {
            _id: applicationId,
            jobId: { $in: ownedJobIds },
            status: application.status,
          },
          {
            $set: {
              status: nextStatus,
              statusUpdatedAt: now,
            },

            $push: {
              statusHistory: {
                status: nextStatus,
                changedBy: new Types.ObjectId(
                  recruiterId
                ),
                actorRole: "recruiter",
                changedAt: now,
              },
            },
          },
          {
            new: true,
            runValidators: true,
          }
        )
          .select("_id status statusUpdatedAt")
          .lean<{
            _id: Types.ObjectId;
            status: IApplication["status"];
            statusUpdatedAt: Date;
          }>()
          .exec();

      if (!updated) {
        res.status(409).json({
          success: false,
          message:
            "Trạng thái đơn vừa thay đổi. "
              + "Hãy tải lại trước khi thao tác.",
        });
        return;
      }

      // ======================================
      // KẾT QUẢ
      // ======================================

      res.json({
        success: true,
        message: "Cập nhật trạng thái thành công.",

        data: {
          id: String(updated._id),
          status: updated.status,
          statusUpdatedAt: updated.statusUpdatedAt,
        },
      });
    } catch (error) {
      console.error(
        "Recruiter update application error:",
        error
      );

      res.status(500).json({
        success: false,
        message: "Không cập nhật được trạng thái.",
      });
    }
  }
);

// ======================================
// 3. XEM CV SNAPSHOT CỦA ĐƠN
// GET /:applicationId/cv
// ======================================

router.get(
  "/:applicationId/cv",
  async (req, res) => {
    try {
      const recruiterId = req.authUser!.id;
      const applicationId = req.params.applicationId;

      // ======================================
      // KIỂM TRA APPLICATION ID
      // ======================================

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

      // ======================================
      // KIỂM TRA QUYỀN SỞ HỮU
      // ======================================

      const ownedJobIds = await getOwnedJobIds(
        recruiterId
      );

      // Recruiter chỉ được xem CV của đơn
      // thuộc tin tuyển dụng do mình quản lý.
      const application =
        await JobApplication.findOne({
          _id: applicationId,
          jobId: { $in: ownedJobIds },
        })
          .select("cvSnapshotFileId")
          .lean<{
            cvSnapshotFileId: Types.ObjectId;
          }>()
          .exec();

      if (!application) {
        res.status(404).json({
          success: false,
          message: "Không tìm thấy đơn ứng tuyển.",
        });
        return;
      }

      // ======================================
      // ĐỌC CV SNAPSHOT TỪ GRIDFS
      // ======================================

      const bucket = getCVBucket();

      const file = await bucket
        .find({
          _id: application.cvSnapshotFileId,
        })
        .limit(1)
        .next();

      if (!file) {
        res.status(404).json({
          success: false,
          message: "Không tìm thấy CV đã nộp.",
        });
        return;
      }

      // ======================================
      // THIẾT LẬP RESPONSE PDF
      // ======================================

      res.setHeader(
        "Content-Type",
        "application/pdf"
      );

      res.setHeader(
        "Content-Disposition",
        'inline; filename="application-cv.pdf"'
      );

      res.setHeader(
        "Cache-Control",
        "private, no-store"
      );

      // ======================================
      // STREAM FILE PDF
      // ======================================

      const stream = bucket.openDownloadStream(
        application.cvSnapshotFileId
      );

      stream.on("error", (error) => {
        console.error(
          "Recruiter download CV error:",
          error
        );

        if (!res.headersSent) {
          res.status(500).json({
            success: false,
            message: "Không đọc được file CV.",
          });
        } else {
          res.destroy(error);
        }
      });

      stream.pipe(res);
    } catch (error) {
      console.error(
        "Recruiter CV error:",
        error
      );

      if (!res.headersSent) {
        res.status(500).json({
          success: false,
          message: "Không tải được CV.",
        });
      } else {
        res.destroy();
      }
    }
  }
);

export default router;

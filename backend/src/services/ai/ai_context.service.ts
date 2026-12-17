
import { Types } from "mongoose";

import { Job } from "../../models/job.model";
import {
  JobApplication,
} from "../../models/application.model";

import {
  CVError,
  findMyCV,
} from "../cv.service";

import {
  JobError,
  getPublicJob,
} from "../job.service";

import { AIError } from "./ai_error";

import {
  normalizeAIText,
  createTextHash,
} from "./ai_hash";

import {
  parseStoredCV,
  parseUploadedCV,
} from "./cv-reader.service";

// ======================================
// 1. TYPES
// ======================================

export type AICVSource =
  | "saved"
  | "uploaded"
  | "application"
  | "none";

export interface CandidateAIInput {
  jobId: string;
  cvId?: string;
}

export interface RecruiterAIInput {
  applicationId: string;
}

export interface AIJobSource {
  title: string;
  description?: string;
  requirements?: string;
  experienceLevel?: string;
  employmentType?: string;
}

export interface AIContext {
  userId: Types.ObjectId;

  role: "candidate" | "recruiter";

  jobId: Types.ObjectId;
  jobTitle: string;

  jdText: string;
  jdHash: string;

  cvId?: Types.ObjectId;
  applicationId?: Types.ObjectId;

  cvName?: string;
  cvSource: AICVSource;

  cvText?: string;
  cvHash?: string;
}

// ======================================
// 2. CONSTANTS
// ======================================

const MAX_JD_LENGTH = 30000;

const EXPERIENCE_LABELS: Record<
  string,
  string
> = {
  intern: "Thực tập sinh",
  fresher: "Fresher",
  junior: "Junior",
  mid: "Middle",
  senior: "Senior",
};

const EMPLOYMENT_LABELS: Record<
  string,
  string
> = {
  full_time: "Toàn thời gian",
  part_time: "Bán thời gian",
  internship: "Thực tập",
  contract: "Hợp đồng",
};

// ======================================
// 3. VALIDATE OBJECT ID
// ======================================

export const requireObjectId = (
  value: string,
  fieldName: string
): Types.ObjectId => {
  if (
    typeof value !== "string" ||
    !/^[a-fA-F0-9]{24}$/.test(value)
  ) {
    throw new AIError(
      400,
      `${fieldName} không hợp lệ`
    );
  }

  return new Types.ObjectId(value);
};

// ======================================
// 4. BUILD JD TEXT
// ======================================

export const buildAIJDText = (
  job: AIJobSource
): string => {
  const sections: string[] = [
    `Vị trí tuyển dụng: ${job.title}`,
  ];

  if (job.experienceLevel) {
    sections.push(
      "Cấp độ kinh nghiệm: " +
        (
          EXPERIENCE_LABELS[
            job.experienceLevel
          ] ?? job.experienceLevel
        )
    );
  }

  if (job.employmentType) {
    sections.push(
      "Hình thức làm việc: " +
        (
          EMPLOYMENT_LABELS[
            job.employmentType
          ] ?? job.employmentType
        )
    );
  }

  if (job.description?.trim()) {
    sections.push(
      "Mô tả công việc:\n" +
        job.description.trim()
    );
  }

  if (job.requirements?.trim()) {
    sections.push(
      "Yêu cầu ứng viên:\n" +
        job.requirements.trim()
    );
  }

  if (
    !job.description?.trim() &&
    !job.requirements?.trim()
  ) {
    throw new AIError(
      422,
      "Tin tuyển dụng chưa có đủ nội dung"
    );
  }

  const jdText = normalizeAIText(
    sections.join("\n\n")
  );

  if (jdText.length < 10) {
    throw new AIError(
      422,
      "Nội dung JD không đủ để phân tích"
    );
  }

  if (jdText.length > MAX_JD_LENGTH) {
    throw new AIError(
      413,
      "Nội dung JD vượt quá giới hạn phân tích"
    );
  }

  return jdText;
};

// ======================================
// 5. HANDLE BUSINESS ERROR
// ======================================

const handleContextError = (
  error: unknown
): never => {
  if (
    error instanceof CVError ||
    error instanceof JobError
  ) {
    throw new AIError(
      error.statusCode,
      error.message
    );
  }

  throw error;
};

// ======================================
// 6. CANDIDATE CONTEXT
// ======================================

export const getCandidateAIContext =
  async (
    candidateId: string,
    input: CandidateAIInput,
    file?: Express.Multer.File,
    requireCV = true
  ): Promise<AIContext> => {
    const userId = requireObjectId(
      candidateId,
      "ID ứng viên"
    );

    const jobId = requireObjectId(
      input.jobId,
      "ID công việc"
    );

    // Không cho phép chọn đồng thời
    // CV có sẵn và CV tải trực tiếp.
    if (input.cvId && file) {
      throw new AIError(
        400,
        "Chỉ được chọn một nguồn CV"
      );
    }

    if (
      requireCV &&
      !input.cvId &&
      !file
    ) {
      throw new AIError(
        400,
        "Vui lòng chọn CV để phân tích"
      );
    }

    try {
      const job = await getPublicJob(
        input.jobId
      );

      const jdText = buildAIJDText(job);

      const context: AIContext = {
        userId,
        role: "candidate",
        jobId,
        jobTitle: job.title,
        jdText,
        jdHash: createTextHash(jdText),
        cvSource: "none",
      };

      // ------------------------------
      // CV có sẵn trong hệ thống
      // ------------------------------

      if (input.cvId) {
        const cvId = requireObjectId(
          input.cvId,
          "ID CV"
        );

        // Kiểm tra CV thuộc ứng viên
        // đang đăng nhập.
        const cv = await findMyCV(
          candidateId,
          input.cvId
        );

        const parsed =
          await parseStoredCV(
            cv.fileId,
            cv.originalFileName
          );

        return {
          ...context,

          cvId,

          cvName:
            cv.title || parsed.fileName,

          cvSource: "saved",

          cvText: parsed.text,
          cvHash: parsed.hash,
        };
      }

      // ------------------------------
      // CV tải trực tiếp
      // ------------------------------

      if (file) {
        const parsed =
          await parseUploadedCV(file);

        return {
          ...context,

          cvName: parsed.fileName,
          cvSource: "uploaded",

          cvText: parsed.text,
          cvHash: parsed.hash,
        };
      }

      // ------------------------------
      // Không có CV
      // Chỉ dùng cho Interview
      // ------------------------------

      return context;
    } catch (error) {
      return handleContextError(error);
    }
  };

// ======================================
// 7. RECRUITER ACCESS CHECK
// ======================================

export const requireRecruiterApplication =
  async (
    recruiterId: string,
    applicationId: string
  ) => {
    const userId = requireObjectId(
      recruiterId,
      "ID nhà tuyển dụng"
    );

    const appId = requireObjectId(
      applicationId,
      "ID hồ sơ ứng tuyển"
    );

    const application =
      await JobApplication.findById(appId);

    if (!application) {
      throw new AIError(
        404,
        "Không tìm thấy hồ sơ ứng tuyển"
      );
    }

    const job = await Job.findOne({
      _id: application.jobId,

      recruiterId: userId,

      companyId: application.companyId,
    });

    if (!job) {
      throw new AIError(
        404,
        "Không tìm thấy hồ sơ ứng tuyển"
      );
    }

    if (
      application.status === "withdrawn"
    ) {
      throw new AIError(
        409,
        "Ứng viên đã rút hồ sơ ứng tuyển"
      );
    }

    return {
      userId,
      application,
      job,
    };
  };

// ======================================
// 8. RECRUITER CONTEXT
// ======================================

export const getRecruiterAIContext =
  async (
    recruiterId: string,
    input: RecruiterAIInput
  ): Promise<AIContext> => {
    const {
      userId,
      application,
      job,
    } = await requireRecruiterApplication(
      recruiterId,
      input.applicationId
    );

    if (
      !application.cvSnapshotFileId
    ) {
      throw new AIError(
        404,
        "Không tìm thấy CV ứng tuyển"
      );
    }

    const jdText = buildAIJDText(job);

    // Sử dụng CV tại thời điểm ứng tuyển.
    // Không sử dụng CV gốc có thể đã thay đổi.
    const parsed = await parseStoredCV(
      application.cvSnapshotFileId,
      application.cvFileNameSnapshot
    );

    return {
      userId,
      role: "recruiter",

      jobId: job._id,
      jobTitle: job.title,

      jdText,
      jdHash: createTextHash(jdText),

      applicationId: application._id,
      cvId: application.cvId,

      cvName:
        application.cvTitleSnapshot ||
        parsed.fileName,

      cvSource: "application",

      cvText: parsed.text,
      cvHash: parsed.hash,
    };
  };

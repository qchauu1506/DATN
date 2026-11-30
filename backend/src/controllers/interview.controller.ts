
import type { Request, Response } from "express";

import {
  createInterviewSchema,
  rescheduleInterviewSchema,
  completeInterviewSchema,
} from "../validators/interview.validator";

import {
  InterviewError,
  scheduleInterview,
  listRecruiterInterviews,
  getRecruiterInterview,
  listCandidateInterviews,
  getCandidateInterview,
  rescheduleInterview,
  cancelInterview,
  completeInterview,
} from "../services/interview.service";

// ======================================
// CÁC HÀM HỖ TRỢ
// ======================================

const handleError = (
  res: Response,
  error: unknown
): void => {
  if (error instanceof InterviewError) {
    res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
    return;
  }

  console.error("Interview API error:", error);

  res.status(500).json({
    success: false,
    message: "Lỗi máy chủ",
  });
};

const invalidData = (
  res: Response,
  issues: Array<{
    path: PropertyKey[];
    message: string;
  }>
): void => {
  res.status(400).json({
    success: false,
    message: "Dữ liệu không hợp lệ",
    errors: issues.map((issue) => ({
      field: issue.path.join("."),
      message: issue.message,
    })),
  });
};

const getId = (
  req: Request,
  res: Response
): string | null => {
  const id = req.params.id;

  if (
    typeof id !== "string" ||
    !/^[a-fA-F0-9]{24}$/.test(id)
  ) {
    res.status(400).json({
      success: false,
      message: "ID đơn ứng tuyển không hợp lệ",
    });
    return null;
  }

  return id;
};

const execute = async (
  res: Response,
  operation: () => Promise<unknown>,
  message: string,
  statusCode = 200
): Promise<void> => {
  try {
    const data = await operation();

    res.status(statusCode).json({
      success: true,
      message,
      data,
    });
  } catch (error) {
    handleError(res, error);
  }
};

// ======================================
// RECRUITER ĐẶT LỊCH
// ======================================

export const create = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = createInterviewSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  const { applicationId, ...schedule } = parsed.data;

  await execute(
    res,
    () => scheduleInterview(
      req.authUser!.id,
      applicationId,
      schedule
    ),
    "Đặt lịch phỏng vấn thành công",
    201
  );
};

// ======================================
// RECRUITER XEM LỊCH
// ======================================

export const listRecruiter = async (
  req: Request,
  res: Response
): Promise<void> => {
  await execute(
    res,
    async () => ({
      interviews: await listRecruiterInterviews(
        req.authUser!.id
      ),
    }),
    "Lấy danh sách phỏng vấn thành công"
  );
};

export const detailRecruiter = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  await execute(
    res,
    () => getRecruiterInterview(
      req.authUser!.id,
      id
    ),
    "Lấy chi tiết lịch phỏng vấn thành công"
  );
};

// ======================================
// CANDIDATE XEM LỊCH
// ======================================

export const listCandidate = async (
  req: Request,
  res: Response
): Promise<void> => {
  await execute(
    res,
    async () => ({
      interviews: await listCandidateInterviews(
        req.authUser!.id
      ),
    }),
    "Lấy lịch phỏng vấn của bạn thành công"
  );
};

export const detailCandidate = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  await execute(
    res,
    () => getCandidateInterview(
      req.authUser!.id,
      id
    ),
    "Lấy chi tiết lịch phỏng vấn thành công"
  );
};

// ======================================
// RECRUITER ĐỔI LỊCH
// ======================================

export const reschedule = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  const parsed = rescheduleInterviewSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    () => rescheduleInterview(
      req.authUser!.id,
      id,
      parsed.data
    ),
    "Đổi lịch phỏng vấn thành công"
  );
};

// ======================================
// RECRUITER HỦY LỊCH
// ======================================

export const cancel = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  await execute(
    res,
    () => cancelInterview(req.authUser!.id, id),
    "Hủy lịch phỏng vấn thành công"
  );
};

// ======================================
// RECRUITER HOÀN TẤT
// ======================================

export const complete = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  const parsed = completeInterviewSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    () => completeInterview(
      req.authUser!.id,
      id,
      parsed.data
    ),
    "Hoàn tất phỏng vấn thành công"
  );
};

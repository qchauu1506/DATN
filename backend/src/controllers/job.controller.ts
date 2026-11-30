
import type { Request, Response } from "express";
import { isValidObjectId } from "mongoose";

import {
  createJobSchema,
  updateJobSchema,
  paginationSchema,
  searchJobsSchema,
} from "../validators/job.validator";

import {
  createJob,
  getMyJobs,
  getMyJob,
  updateJob,
  publishJob,
  closeJob,
  deleteDraftJob,
  searchPublicJobs,
  getPublicJob,
  JobError,
} from "../services/job.service";

// ======================================
// HÀM HỖ TRỢ
// ======================================

const sendValidationError = (
  res: Response,
  issues: {
    path: PropertyKey[];
    message: string;
  }[]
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

const sendError = (
  res: Response,
  error: unknown
): void => {
  if (error instanceof JobError) {
    res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
    return;
  }

  console.error("Job API error:", error);

  res.status(500).json({
    success: false,
    message: "Lỗi máy chủ. Vui lòng thử lại sau.",
  });
};

// Gọi Service và trả dữ liệu thống nhất
const execute = async (
  res: Response,
  action: () => Promise<unknown>,
  message: string,
  statusCode = 200
): Promise<void> => {
  try {
    const data = await action();

    res.status(statusCode).json({
      success: true,
      message,
      data,
    });
  } catch (error) {
    sendError(res, error);
  }
};

// Kiểm tra ID trong URL
const getJobId = (
  req: Request,
  res: Response
): string | null => {
  const id = req.params.id;

  if (
    typeof id !== "string" ||
    !isValidObjectId(id)
  ) {
    res.status(400).json({
      success: false,
      message: "ID tin tuyển dụng không hợp lệ",
    });
    return null;
  }

  return id;
};

// ======================================
// RECRUITER: TẠO TIN
// ======================================

export const create = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = createJobSchema.safeParse(req.body);

  if (!parsed.success) {
    sendValidationError(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    async () => ({
      job: await createJob(
        req.authUser!.id,
        parsed.data
      ),
    }),
    "Tạo bản nháp tuyển dụng thành công",
    201
  );
};

// ======================================
// RECRUITER: DANH SÁCH TIN CỦA MÌNH
// ======================================

export const getMine = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = paginationSchema.safeParse(
    req.query
  );

  if (!parsed.success) {
    sendValidationError(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    () => getMyJobs(req.authUser!.id, parsed.data),
    "Lấy danh sách tin tuyển dụng thành công"
  );
};

// ======================================
// RECRUITER: CHI TIẾT TIN CỦA MÌNH
// ======================================

export const getMineById = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getJobId(req, res);
  if (!id) return;

  await execute(
    res,
    async () => ({
      job: await getMyJob(req.authUser!.id, id),
    }),
    "Lấy thông tin tin tuyển dụng thành công"
  );
};

// ======================================
// RECRUITER: CHỈNH SỬA TIN
// ======================================

export const update = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getJobId(req, res);
  if (!id) return;

  const parsed = updateJobSchema.safeParse(req.body);

  if (!parsed.success) {
    sendValidationError(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    async () => ({
      job: await updateJob(
        req.authUser!.id,
        id,
        parsed.data
      ),
    }),
    "Cập nhật tin tuyển dụng thành công"
  );
};

// ======================================
// RECRUITER: XUẤT BẢN TIN
// ======================================

export const publish = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getJobId(req, res);
  if (!id) return;

  await execute(
    res,
    async () => ({
      job: await publishJob(req.authUser!.id, id),
    }),
    "Xuất bản tin tuyển dụng thành công"
  );
};

// ======================================
// RECRUITER: ĐÓNG TIN
// ======================================

export const close = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getJobId(req, res);
  if (!id) return;

  await execute(
    res,
    async () => ({
      job: await closeJob(req.authUser!.id, id),
    }),
    "Đóng tin tuyển dụng thành công"
  );
};

// ======================================
// RECRUITER: XÓA BẢN NHÁP
// ======================================

export const removeDraft = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getJobId(req, res);
  if (!id) return;

  await execute(
    res,
    () => deleteDraftJob(req.authUser!.id, id),
    "Xóa bản nháp thành công"
  );
};

// ======================================
// CÔNG KHAI: DANH SÁCH VIỆC LÀM
// ======================================

export const getPublicList = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = searchJobsSchema.safeParse(
    req.query
  );

  if (!parsed.success) {
    sendValidationError(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    () => searchPublicJobs(parsed.data),
    "Lấy danh sách việc làm thành công"
  );
};

// ======================================
// CÔNG KHAI: CHI TIẾT VIỆC LÀM
// ======================================

export const getPublicDetail = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getJobId(req, res);
  if (!id) return;

  await execute(
    res,
    async () => ({
      job: await getPublicJob(id),
    }),
    "Lấy chi tiết việc làm thành công"
  );
};

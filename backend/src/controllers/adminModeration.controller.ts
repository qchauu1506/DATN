
import type { Request, Response } from "express";

import {
  adminCompanyQuerySchema,
  companyModerationSchema,
  adminJobQuerySchema,
  closeJobSchema,
  adminCategoryQuerySchema,
  createAdminCategorySchema,
  updateAdminCategorySchema,
} from "../validators/adminModeration.validator";

import {
  AdminModerationError,
  listAdminCompanies,
  getAdminCompany,
  moderateCompany,
  listAdminJobs,
  getAdminJob,
  closeJobByAdmin,
  listAdminCategories,
  createAdminCategory,
  updateAdminCategory,
} from "../services/adminModeration.service";

// ======================================
// HỖ TRỢ XỬ LÝ LỖI
// ======================================

const handleError = (res: Response, error: unknown) => {
  if (error instanceof AdminModerationError) {
    res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
    return;
  }

  console.error("Admin moderation error:", error);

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
) => {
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
      message: "ID không hợp lệ",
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
// CÔNG TY
// ======================================

export const adminListCompanies = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = adminCompanyQuerySchema.safeParse(
    req.query
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    () => listAdminCompanies(parsed.data),
    "Lấy danh sách công ty thành công"
  );
};

export const adminCompanyDetail = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  await execute(
    res,
    () => getAdminCompany(id),
    "Lấy thông tin công ty thành công"
  );
};

export const adminChangeCompanyStatus = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  const parsed = companyModerationSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    () =>
      moderateCompany(
        req.authUser!.id,
        id,
        parsed.data
      ),
    "Cập nhật trạng thái công ty thành công"
  );
};

// ======================================
// TIN TUYỂN DỤNG
// ======================================

export const adminListJobs = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = adminJobQuerySchema.safeParse(
    req.query
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    () => listAdminJobs(parsed.data),
    "Lấy danh sách tin tuyển dụng thành công"
  );
};

export const adminJobDetail = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  await execute(
    res,
    () => getAdminJob(id),
    "Lấy chi tiết tin tuyển dụng thành công"
  );
};

export const adminCloseJob = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  const parsed = closeJobSchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    () =>
      closeJobByAdmin(
        req.authUser!.id,
        id,
        parsed.data
      ),
    "Đóng tin tuyển dụng thành công"
  );
};

// ======================================
// DANH MỤC CÔNG VIỆC
// ======================================

export const adminListCategories = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = adminCategoryQuerySchema.safeParse(
    req.query
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    () => listAdminCategories(parsed.data),
    "Lấy danh sách danh mục thành công"
  );
};

export const adminCreateCategory = async (
  req: Request,
  res: Response
): Promise<void> => {
  const parsed = createAdminCategorySchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    async () => ({
      category: await createAdminCategory(parsed.data),
    }),
    "Tạo danh mục thành công",
    201
  );
};

export const adminUpdateCategory = async (
  req: Request,
  res: Response
): Promise<void> => {
  const id = getId(req, res);
  if (!id) return;

  const parsed = updateAdminCategorySchema.safeParse(
    req.body
  );

  if (!parsed.success) {
    invalidData(res, parsed.error.issues);
    return;
  }

  await execute(
    res,
    async () => ({
      category: await updateAdminCategory(
        id,
        parsed.data
      ),
    }),
    "Cập nhật danh mục thành công"
  );
};

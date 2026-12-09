import { Types } from "mongoose";
import type { HydratedDocument } from "mongoose";
import { Company } from "../models/company.model";
import type { ICompany } from "../models/company.model";
import type { CreateCompanyInput, UpdateCompanyInput } from "../validators/company.validator";

export class CompanyAlreadyExistsError extends Error {
  constructor() { super("Bạn đã có hồ sơ công ty"); }
}
export class CompanyNotFoundError extends Error {
  constructor() { super("Bạn chưa tạo hồ sơ công ty"); }
}
export class CompanySuspendedError extends Error {
  constructor() { super("Công ty đang bị tạm khóa. Vui lòng liên hệ quản trị viên."); }
}

const formatCompany = (company: HydratedDocument<ICompany>) => ({
  id: String(company._id),
  recruiterId: String(company.recruiterId),
  name: company.name,
  industry: company.industry,
  companySize: company.companySize,
  address: company.address,
  description: company.description ?? "",
  website: company.website ?? "",
  logoUrl: company.logoUrl ?? null,
  taxCode: company.taxCode ?? "",
  email: company.email ?? "",
  phone: company.phone ?? "",
  city: company.city ?? "",
  status: company.status ?? "active",
  moderationReason: company.moderationReason ?? "",
  createdAt: company.createdAt,
  updatedAt: company.updatedAt,
});

export const createCompany = async (recruiterId: string, input: CreateCompanyInput) => {
  const existing = await Company.exists({ recruiterId });
  if (existing) throw new CompanyAlreadyExistsError();
  const company = await Company.create({ ...input, recruiterId: new Types.ObjectId(recruiterId) });
  return formatCompany(company);
};

export const getMyCompany = async (recruiterId: string) => {
  const company = await Company.findOne({ recruiterId });
  if (!company) throw new CompanyNotFoundError();
  return formatCompany(company);
};

export const updateMyCompany = async (recruiterId: string, input: UpdateCompanyInput) => {
  // Kiểm tra ngay trong điều kiện cập nhật để không ghi vào công ty đã bị khóa.
  const company = await Company.findOneAndUpdate(
    { recruiterId, status: { $ne: "suspended" } },
    { $set: input },
    { returnDocument: "after", runValidators: true }
  );
  if (!company) {
    if (await Company.exists({ recruiterId })) throw new CompanySuspendedError();
    throw new CompanyNotFoundError();
  }
  return formatCompany(company);
};

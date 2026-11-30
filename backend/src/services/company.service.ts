import { Types } from "mongoose";
import type { HydratedDocument } from "mongoose";

import {
  Company,
} from "../models/company.model";

import type {
  ICompany,
} from "../models/company.model";

import type {
  CreateCompanyInput,
  UpdateCompanyInput,
} from "../validators/company.validator";

// Các lỗi nghiệp vụ
export class CompanyAlreadyExistsError extends Error {
  constructor() {
    super("Bạn đã có hồ sơ công ty");
  }
}

export class CompanyNotFoundError extends Error {
  constructor() {
    super("Bạn chưa tạo hồ sơ công ty");
  }
}

// Định dạng dữ liệu trả về cho frontend
const formatCompany = (
  company: HydratedDocument<ICompany>
) => ({
  id: String(company._id),
  recruiterId: String(company.recruiterId),
  name: company.name,
  industry: company.industry,
  companySize: company.companySize,
  address: company.address,
  description: company.description ?? "",
  website: company.website ?? "",
  logoUrl: company.logoUrl ?? null,
  createdAt: company.createdAt,
  updatedAt: company.updatedAt,
});

// ==================================
// 1. TẠO CÔNG TY
// ==================================

export const createCompany = async (
  recruiterId: string,
  input: CreateCompanyInput
) => {
  const existing = await Company.exists({
    recruiterId,
  });

  if (existing) {
    throw new CompanyAlreadyExistsError();
  }

  const company = await Company.create({
    ...input,
    recruiterId: new Types.ObjectId(recruiterId),
  });

  return formatCompany(company);
};

// ==================================
// 2. LẤY CÔNG TY CỦA MÌNH
// ==================================

export const getMyCompany = async (
  recruiterId: string
) => {
  const company = await Company.findOne({
    recruiterId,
  });

  if (!company) {
    throw new CompanyNotFoundError();
  }

  return formatCompany(company);
};

// ==================================
// 3. CẬP NHẬT CÔNG TY
// ==================================

export const updateMyCompany = async (
  recruiterId: string,
  input: UpdateCompanyInput
) => {
  const company = await Company.findOneAndUpdate(
    {
      recruiterId,
    },
    {
      $set: input,
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!company) {
    throw new CompanyNotFoundError();
  }

  return formatCompany(company);
};
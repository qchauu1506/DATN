
import {
  Types,
  type HydratedDocument,
} from "mongoose";

import {
  CandidateProfile,
  type ICandidateProfile,
} from "../models/candidateProfile.model";

import type {
  CreateCandidateProfileInput,
  UpdateCandidateProfileInput,
} from "../validators/candidateProfile.validator";

// ===================================
// LỖI NGHIỆP VỤ
// ===================================

export class ProfileError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string
  ) {
    super(message);
    this.name = "ProfileError";
  }
}

// ===================================
// CHUẨN HÓA DỮ LIỆU TRẢ VỀ
// ===================================

const formatProfile = (
  profile: HydratedDocument<ICandidateProfile>
) => ({
  id: String(profile._id),
  userId: String(profile.userId),

  headline: profile.headline,
  phone: profile.phone ?? "",
  location: profile.location,
  about: profile.about ?? "",

  skills: profile.skills,
  education: profile.education,
  experience: profile.experience,

  portfolioUrl: profile.portfolioUrl ?? "",

  createdAt: profile.createdAt,
  updatedAt: profile.updatedAt,
});

// ===================================
// 1. TẠO HỒ SƠ ỨNG VIÊN
// ===================================

export const createCandidateProfile = async (
  userId: string,
  input: CreateCandidateProfileInput
) => {
  const existing = await CandidateProfile.exists({
    userId,
  });

  if (existing) {
    throw new ProfileError(
      409,
      "Bạn đã có hồ sơ ứng viên"
    );
  }

  const profile = await CandidateProfile.create({
    ...input,
    userId: new Types.ObjectId(userId),

    skills: input.skills ?? [],
    education: input.education ?? [],
    experience: input.experience ?? [],
  });

  return formatProfile(profile);
};

// ===================================
// 2. XEM HỒ SƠ CỦA MÌNH
// ===================================

export const getMyCandidateProfile = async (
  userId: string
) => {
  const profile = await CandidateProfile.findOne({
    userId,
  });

  if (!profile) {
    throw new ProfileError(
      404,
      "Bạn chưa tạo hồ sơ ứng viên"
    );
  }

  return formatProfile(profile);
};

// ===================================
// 3. CẬP NHẬT HỒ SƠ
// ===================================

export const updateMyCandidateProfile = async (
  userId: string,
  input: UpdateCandidateProfileInput
) => {
  const profile =
    await CandidateProfile.findOneAndUpdate(
      {
        userId,
      },
      {
        $set: input,
      },
      {
        new: true,
        runValidators: true,
      }
    );

  if (!profile) {
    throw new ProfileError(
      404,
      "Bạn chưa tạo hồ sơ ứng viên"
    );
  }

  return formatProfile(profile);
};

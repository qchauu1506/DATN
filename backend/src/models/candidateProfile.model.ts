
import { Schema, model, Types } from "mongoose";

// ===================================
// HỌC VẤN
// ===================================

export interface IEducation {
  school: string;
  degree: string;
  major?: string;
  startDate: string;
  endDate?: string;
  fullName?: string;
contactEmail?: string;
currentLocation?: string;
preferredLocations?: string[];
willingToRelocate?: boolean;
}

const educationSchema = new Schema<IEducation>(
  {
    school: {
      type: String,
      required: true,
      trim: true,
    },
    degree: {
      type: String,
      required: true,
      trim: true,
    },
    major: {
      type: String,
      trim: true,
    },
    startDate: {
      type: String,
      required: true,
    },
    endDate: {
      type: String,
    },
  },
  { _id: false }
);

// ===================================
// KINH NGHIỆM LÀM VIỆC
// ===================================

export interface IExperience {
  company: string;
  position: string;
  startDate: string;
  endDate?: string;
  description?: string;
}

const experienceSchema = new Schema<IExperience>(
  {
    company: {
      type: String,
      required: true,
      trim: true,
    },
    position: {
      type: String,
      required: true,
      trim: true,
    },
    startDate: {
      type: String,
      required: true,
    },
    endDate: {
      type: String,
    },
    description: {
      type: String,
      trim: true,
    },
  },
  { _id: false }
);

// ===================================
// HỒ SƠ ỨNG VIÊN
// ===================================

export interface ICandidateProfile {
  userId: Types.ObjectId;

  headline: string;
  phone?: string;
  location: string;
  about?: string;

  skills: string[];
  education: IEducation[];
  experience: IExperience[];

  portfolioUrl?: string;

  createdAt?: Date;
  updatedAt?: Date;
}

const candidateProfileSchema =
  new Schema<ICandidateProfile>(
    {
      userId: {
        type: Schema.Types.ObjectId,
        ref: "User",
        required: true,
        unique: true,
        immutable: true,
      },

      headline: {
        type: String,
        required: true,
        trim: true,
        minlength: 5,
        maxlength: 150,
      },

      phone: {
        type: String,
        trim: true,
      },

      location: {
        type: String,
        required: true,
        trim: true,
        maxlength: 200,
      },

      about: {
        type: String,
        trim: true,
        maxlength: 3000,
        default: "",
      },

      skills: {
        type: [String],
        default: [],
      },

      education: {
        type: [educationSchema],
        default: [],
      },

      experience: {
        type: [experienceSchema],
        default: [],
      },

      portfolioUrl: {
        type: String,
        trim: true,
      },
    },
    {
      timestamps: true,
    }
  );

export const CandidateProfile =
  model<ICandidateProfile>(
    "CandidateProfile",
    candidateProfileSchema
  );


import mongoose from "mongoose";
import { User } from "../models/user.model";
import { Company } from "../models/company.model";
import { JobCategory } from "../models/jobCategory.model";
import { Job } from "../models/job.model";
import { CandidateProfile } from "../models/candidateProfile.model";
import { CV } from "../models/cv.model";
import { JobApplication } from "../models/application.model";
import { Report } from "../models/report.model";

export const connectDatabase = async (): Promise<void> => {
  const mongoUri = process.env.MONGODB_URI;

  if (!mongoUri) {
    throw new Error("Thiếu MONGODB_URI trong file .env");
  }

  await mongoose.connect(mongoUri, {
    
    dbName: "recruitment_app",
    serverSelectionTimeoutMS: 10000,
  });
  await User.init();
  await Company.init();
  await JobCategory.init();
  await Job.init();
  await CandidateProfile.init();
  await CV.init();
  await JobApplication.init();
  await Report.init();

  console.log("✅ Kết nối MongoDB Atlas thành công!");
  console.log("📦 Database: recruitment_app");
};

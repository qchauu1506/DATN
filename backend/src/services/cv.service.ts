
import mongoose, {
  Types,
  type HydratedDocument,
} from "mongoose";

import { Readable } from "node:stream";
import { pipeline } from "node:stream/promises";

import {
  CV,
  type ICV,
} from "../models/cv.model";

import type {
  CreateCVInput,
  UpdateCVInput,
} from "../validators/cv.validator";

// ==================================
// CẤU HÌNH
// ==================================

const MAX_CVS_PER_USER = 10;

// ==================================
// LỖI NGHIỆP VỤ
// ==================================

export class CVError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string
  ) {
    super(message);
    this.name = "CVError";
  }
}

// ==================================
// KẾT NỐI GRIDFS
// ==================================

export const getCVBucket = () => {
  const db = mongoose.connection.db;

  if (!db) {
    throw new Error("MongoDB chưa kết nối");
  }

  return new mongoose.mongo.GridFSBucket(db, {
    bucketName: "cvFiles",
  });
};

// ==================================
// CHUẨN HÓA KẾT QUẢ
// ==================================

const formatCV = (cv: HydratedDocument<ICV>) => ({
  id: String(cv._id),
  title: cv.title,
  originalFileName: cv.originalFileName,
  fileSize: cv.fileSize,
  mimeType: cv.mimeType,
  createdAt: cv.createdAt,
  updatedAt: cv.updatedAt,
});

// ==================================
// 1. TẠO CV VÀ LƯU PDF
// ==================================

export const createCV = async (
  userId: string,
  input: CreateCVInput,
  file: Express.Multer.File
) => {
  // Giới hạn số CV của mỗi ứng viên
  const count = await CV.countDocuments({
    userId,
  });

  if (count >= MAX_CVS_PER_USER) {
    throw new CVError(
      409,
      "Bạn đã đạt giới hạn 10 CV"
    );
  }

  const bucket = getCVBucket();

  // Không sử dụng tên gốc để tạo đường dẫn
  const storageFileName = "candidate-cv.pdf";

  const uploadStream = bucket.openUploadStream(
    storageFileName,
    {
      metadata: {
        userId,
        mimeType: "application/pdf",
      },
    }
  );

  const fileId = uploadStream.id;

  try {
    // Lưu dữ liệu PDF vào MongoDB GridFS
    await pipeline(
      Readable.from(file.buffer),
      uploadStream
    );
  } catch (error) {
    // Cố gắng dọn dữ liệu nếu upload lỗi
    try {
      await bucket.delete(fileId);
    } catch {
      // File có thể chưa được tạo hoàn chỉnh
    }

    throw error;
  }

  // Loại bỏ các ký tự không phù hợp
  const originalFileName = file.originalname
    .replace(/[\\/\u0000-\u001f\u007f]/g, "_")
    .slice(0, 160);

  try {
    // Lưu thông tin CV vào collection cvs
    const cv = await CV.create({
      userId: new Types.ObjectId(userId),
      fileId,
      title: input.title,
      originalFileName,
      fileSize: file.size,
      mimeType: "application/pdf",
    });

    return formatCV(cv);
  } catch (error) {
    // Nếu lưu metadata lỗi thì xóa file vừa upload
    try {
      await bucket.delete(fileId);
    } catch (cleanupError) {
      console.error(
        "CV cleanup error:",
        cleanupError
      );
    }

    throw error;
  }
};

// ==================================
// 2. LẤY DANH SÁCH CV
// ==================================

export const getMyCVs = async (
  userId: string
) => {
  const cvs = await CV.find({
    userId,
  }).sort({
    createdAt: -1,
  });

  return cvs.map(formatCV);
};

// ==================================
// 3. LẤY CV THEO ID VÀ CHỦ SỞ HỮU
// ==================================

export const findMyCV = async (
  userId: string,
  cvId: string
) => {
  const cv = await CV.findOne({
    _id: cvId,
    userId,
  });

  if (!cv) {
    throw new CVError(
      404,
      "Không tìm thấy CV"
    );
  }

  return cv;
};

export const getMyCV = async (
  userId: string,
  cvId: string
) => {
  const cv = await findMyCV(userId, cvId);

  return formatCV(cv);
};

// ==================================
// 4. ĐỔI TÊN CV
// ==================================

export const updateMyCV = async (
  userId: string,
  cvId: string,
  input: UpdateCVInput
) => {
  const cv = await CV.findOneAndUpdate(
    {
      _id: cvId,
      userId,
    },
    {
      $set: {
        title: input.title,
      },
    },
    {
      new: true,
      runValidators: true,
    }
  );

  if (!cv) {
    throw new CVError(
      404,
      "Không tìm thấy CV"
    );
  }

  return formatCV(cv);
};

// ==================================
// 5. XÓA CV
// ==================================

export const deleteMyCV = async (
  userId: string,
  cvId: string
) => {
  const cv = await CV.findOneAndDelete({
    _id: cvId,
    userId,
  });

  if (!cv) {
    throw new CVError(
      404,
      "Không tìm thấy CV"
    );
  }

  // Dọn nội dung PDF trong GridFS
  try {
    await getCVBucket().delete(cv.fileId);
  } catch (error) {
    // CV đã bị xóa khỏi danh sách.
    // Ghi log để xử lý file mồ côi sau.
    console.error(
      "GridFS cleanup required:",
      cv.fileId,
      error
    );
  }

  return {
    deleted: true,
  };
};

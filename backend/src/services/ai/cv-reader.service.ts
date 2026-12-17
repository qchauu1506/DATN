
import { Types } from "mongoose";
import { PDFParse } from "pdf-parse";
import mammoth from "mammoth";

import { getCVBucket } from "../cv.service";
import { AIError } from "./ai_error";

import {
  normalizeAIText,
  createTextHash,
} from "./ai_hash";

// ======================================
// 1. CONFIGURATION
// ======================================

export const MAX_AI_CV_BYTES =
  5 * 1024 * 1024;

const MAX_CV_TEXT_LENGTH = 50000;
const MIN_CV_TEXT_LENGTH = 30;
const MAX_PDF_PAGES = 30;

export type AICVFormat = "pdf" | "docx";

export interface AIParsedCV {
  fileName: string;
  format: AICVFormat;
  text: string;
  hash: string;
}

// ======================================
// 2. NORMALIZE FILE NAME
// ======================================

const normalizeFileName = (
  fileName: string
): string => {
  return (
    fileName
      .replace(
        /[\\/\u0000-\u001F\u007F]/g,
        "_"
      )
      .trim()
      .slice(0, 255) || "CV"
  );
};

// ======================================
// 3. VALIDATE FILE
// ======================================

const validateFile = (
  buffer: Buffer,
  fileName: string
): AICVFormat => {
  if (!buffer.length) {
    throw new AIError(
      422,
      "File CV không có nội dung"
    );
  }

  if (buffer.length > MAX_AI_CV_BYTES) {
    throw new AIError(
      413,
      "Dung lượng CV không được vượt quá 5 MB"
    );
  }

  const lowerName =
    fileName.trim().toLowerCase();

  if (lowerName.endsWith(".pdf")) {
    const isPDF =
      buffer
        .subarray(0, 5)
        .toString("ascii") === "%PDF-";

    if (!isPDF) {
      throw new AIError(
        422,
        "File PDF không hợp lệ"
      );
    }

    return "pdf";
  }

  if (lowerName.endsWith(".docx")) {
    const isZip =
      buffer.length >= 4 &&
      buffer[0] === 0x50 &&
      buffer[1] === 0x4b &&
      buffer[2] === 0x03 &&
      buffer[3] === 0x04;

    if (!isZip) {
      throw new AIError(
        422,
        "File DOCX không hợp lệ"
      );
    }

    return "docx";
  }

  throw new AIError(
    415,
    "Chỉ hỗ trợ CV định dạng PDF và DOCX"
  );
};

// ======================================
// 4. EXTRACT PDF TEXT
// ======================================

const extractPDFText = async (
  buffer: Buffer
): Promise<string> => {
  const parser = new PDFParse({
    data: new Uint8Array(buffer),
  });

  try {
    const info = await parser.getInfo();

    if (info.total > MAX_PDF_PAGES) {
      throw new AIError(
        413,
        "File PDF không được vượt quá 30 trang"
      );
    }

    const result = await parser.getText();

    return result.text;
  } catch (error) {
    if (error instanceof AIError) {
      throw error;
    }

    throw new AIError(
      422,
      "Không thể đọc file PDF. " +
        "Vui lòng kiểm tra file có bị lỗi " +
        "hoặc được bảo vệ bằng mật khẩu không."
    );
  } finally {
    await parser
      .destroy()
      .catch(() => undefined);
  }
};

// ======================================
// 5. EXTRACT DOCX TEXT
// ======================================

const extractDOCXText = async (
  buffer: Buffer
): Promise<string> => {
  try {
    const result =
      await mammoth.extractRawText({
        buffer,
      });

    return result.value;
  } catch {
    throw new AIError(
      422,
      "Không thể đọc nội dung file DOCX"
    );
  }
};

// ======================================
// 6. PARSE CV BUFFER
// ======================================

export const parseCVBuffer = async (
  buffer: Buffer,
  fileName: string
): Promise<AIParsedCV> => {
  const format = validateFile(
    buffer,
    fileName
  );

  const rawText =
    format === "pdf"
      ? await extractPDFText(buffer)
      : await extractDOCXText(buffer);

  const text = normalizeAIText(rawText);

  if (text.length < MIN_CV_TEXT_LENGTH) {
    throw new AIError(
      422,
      "Không đọc được đủ nội dung CV. " +
        "Vui lòng sử dụng CV có văn bản " +
        "thay vì file scan hoặc ảnh."
    );
  }

  if (text.length > MAX_CV_TEXT_LENGTH) {
    throw new AIError(
      413,
      "Nội dung CV vượt quá giới hạn phân tích"
    );
  }

  return {
    fileName: normalizeFileName(fileName),
    format,
    text,
    hash: createTextHash(text),
  };
};

// ======================================
// 7. READ CV FROM GRIDFS
// ======================================

const readCVFromGridFS = async (
  fileId: Types.ObjectId
): Promise<Buffer> => {
  const bucket = getCVBucket();

  const file = await bucket
    .find({ _id: fileId })
    .limit(1)
    .next();

  if (!file) {
    throw new AIError(
      404,
      "Không tìm thấy file CV"
    );
  }

  if (file.length <= 0) {
    throw new AIError(
      422,
      "File CV không có nội dung"
    );
  }

  if (file.length > MAX_AI_CV_BYTES) {
    throw new AIError(
      413,
      "Dung lượng CV vượt quá 5 MB"
    );
  }

  const stream =
    bucket.openDownloadStream(fileId);

  const chunks: Buffer[] = [];

  let totalBytes = 0;

  try {
    for await (const chunk of stream) {
      const buffer = Buffer.isBuffer(chunk)
        ? chunk
        : Buffer.from(chunk);

      totalBytes += buffer.length;

      if (totalBytes > MAX_AI_CV_BYTES) {
        throw new AIError(
          413,
          "Dung lượng CV vượt quá 5 MB"
        );
      }

      chunks.push(buffer);
    }

    return Buffer.concat(
      chunks,
      totalBytes
    );
  } catch (error) {
    if (error instanceof AIError) {
      throw error;
    }

    throw new AIError(
      500,
      "Không thể đọc CV từ kho lưu trữ"
    );
  } finally {
    stream.destroy();
  }
};

// ======================================
// 8. PARSE SAVED CV
// ======================================

/**
 * Chỉ gọi sau khi đã xác minh quyền
 * truy cập CV hoặc hồ sơ ứng tuyển.
 */
export const parseStoredCV = async (
  fileId: Types.ObjectId,
  fileName: string
): Promise<AIParsedCV> => {
  const buffer =
    await readCVFromGridFS(fileId);

  return parseCVBuffer(
    buffer,
    fileName
  );
};

// ======================================
// 9. PARSE UPLOADED CV
// ======================================

export const parseUploadedCV = async (
  file: Express.Multer.File
): Promise<AIParsedCV> => {
  if (!file || !file.buffer) {
    throw new AIError(
      400,
      "Vui lòng chọn file CV"
    );
  }

  return parseCVBuffer(
    file.buffer,
    file.originalname
  );
};


import { createHash } from "node:crypto";

/**
 * Chuẩn hóa nội dung văn bản.
 *
 * Không chuyển toàn bộ sang chữ thường
 * vì cần giữ nguyên nội dung chuyên môn.
 */
export const normalizeAIText = (
  text: string
): string => {
  return text
    .normalize("NFC")
    .replace(/\r\n?/g, "\n")
    .replace(
      /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g,
      ""
    )
    .replace(/[\u200B\uFEFF]/g, "")
    .replace(/\u00A0/g, " ")
    .replace(/[ \t]+/g, " ")
    .replace(/ *\n */g, "\n")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
};

/**
 * Tạo SHA-256 hash từ nội dung văn bản.
 */
export const createTextHash = (
  text: string
): string => {
  const normalized = normalizeAIText(text);

  return createHash("sha256")
    .update(normalized, "utf8")
    .digest("hex");
};

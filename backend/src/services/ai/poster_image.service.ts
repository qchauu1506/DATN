
import sharp from "sharp";
import { AIError } from "./ai_error";

export const MAX_POSTER_SOURCE_BYTES =
  2 * 1024 * 1024;

const MAX_INPUT_PIXELS = 25_000_000;

const MAX_IMAGE_DIMENSION = 1920;

export const POSTER_IMAGE_MIME_TYPES = [
  "image/jpeg",
  "image/png",
  "image/webp",
] as const;

export type PosterImageMimeType =
  (typeof POSTER_IMAGE_MIME_TYPES)[number];

export interface PosterSourceImage {
  buffer: Buffer;
  mimeType: "image/png";
  width: number;
  height: number;
  dominantColor: string;
}

function detectImageMime(
  buffer: Buffer,
): PosterImageMimeType | null {
  if (buffer.length < 12) {
    return null;
  }

  // JPEG
  if (
    buffer[0] === 0xff &&
    buffer[1] === 0xd8 &&
    buffer[2] === 0xff
  ) {
    return "image/jpeg";
  }

  // PNG
  const pngSignature = Buffer.from([
    0x89, 0x50, 0x4e, 0x47,
    0x0d, 0x0a, 0x1a, 0x0a,
  ]);

  if (
    buffer.subarray(0, 8).equals(pngSignature)
  ) {
    return "image/png";
  }

  // WebP
  if (
    buffer.toString("ascii", 0, 4) === "RIFF" &&
    buffer.toString("ascii", 8, 12) === "WEBP"
  ) {
    return "image/webp";
  }

  return null;
}

function rgbToHex(
  r: number,
  g: number,
  b: number,
): string {
  const toHex = (value: number): string =>
    Math.max(
      0,
      Math.min(255, Math.round(value)),
    )
      .toString(16)
      .padStart(2, "0");

  return (
    "#" +
    toHex(r) +
    toHex(g) +
    toHex(b)
  ).toUpperCase();
}

export async function preparePosterSourceImage(
  file?: Express.Multer.File,
): Promise<PosterSourceImage | null> {
  if (!file) {
    return null;
  }

  if (
    !file.buffer ||
    file.buffer.length === 0
  ) {
    throw new AIError(
      400,
      "Ảnh quảng bá không hợp lệ.",
    );
  }

  if (
    file.buffer.length >
    MAX_POSTER_SOURCE_BYTES
  ) {
    throw new AIError(
      413,
      "Ảnh quảng bá không được vượt quá 2 MB.",
    );
  }

  const detectedMime = detectImageMime(
    file.buffer,
  );

  if (
    !detectedMime ||
    detectedMime !== file.mimetype
  ) {
    throw new AIError(
      415,
      "Chỉ hỗ trợ ảnh JPG, PNG hoặc WebP hợp lệ.",
    );
  }

  try {
    const image = sharp(file.buffer, {
      failOn: "error",
      limitInputPixels: MAX_INPUT_PIXELS,
    });

    const metadata = await image.metadata();

    if (
      !metadata.width ||
      !metadata.height
    ) {
      throw new AIError(
        400,
        "Không thể xác định kích thước ảnh.",
      );
    }

    if ((metadata.pages ?? 1) > 1) {
      throw new AIError(
        400,
        "Không hỗ trợ ảnh động.",
      );
    }

    if (
      metadata.width *
        metadata.height >
      MAX_INPUT_PIXELS
    ) {
      throw new AIError(
        400,
        "Kích thước ảnh quảng bá quá lớn.",
      );
    }

    const normalized = await image
      .rotate()
      .resize({
        width: MAX_IMAGE_DIMENSION,
        height: MAX_IMAGE_DIMENSION,
        fit: "inside",
        withoutEnlargement: true,
      })
      .toColourspace("srgb")
      .png({
        compressionLevel: 9,
      })
      .toBuffer({
        resolveWithObject: true,
      });

    const stats = await sharp(
      normalized.data,
    ).stats();

    const dominantColor = rgbToHex(
      stats.dominant.r,
      stats.dominant.g,
      stats.dominant.b,
    );

    return {
      buffer: normalized.data,
      mimeType: "image/png",
      width: normalized.info.width,
      height: normalized.info.height,
      dominantColor,
    };
  } catch (error) {
    if (error instanceof AIError) {
      throw error;
    }

    throw new AIError(
      400,
      "Không thể xử lý ảnh quảng bá. " +
        "Vui lòng sử dụng ảnh hợp lệ khác.",
    );
  }
}

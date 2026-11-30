
import {
  type Request,
  type RequestHandler,
  type Router,
  raw,
} from "express";

import { Types } from "mongoose";
import sharp from "sharp";

import { UserAvatar } from "../models/userAvatar.model";

type UserIdResolver = (
  request: Request
) => string | undefined;

const MAX_AVATAR_BYTES = 2 * 1024 * 1024;

// Tái sử dụng router và middleware xác thực
// của module Account hiện tại.
export function registerAvatarRoutes(
  router: Router,
  authenticate: RequestHandler,
  getUserId: UserIdResolver
): void {
  
const ensureUserId = (
  req: Request
): string | null => {
  const userId = getUserId(req);

  console.log(
    "[AVATAR DEBUG] User ID:",
    userId ?? "UNDEFINED"
  );

  if (!userId || !Types.ObjectId.isValid(userId)) {
    return null;
  }

  return userId;
};


  // ======================================
  // 1. XEM AVATAR CỦA MÌNH
  // ======================================
  router.get(
    "/avatar",
    authenticate,
    async (req, res) => {
      try {
        const userId = ensureUserId(req);

        if (!userId) {
          res.status(401).json({
            success: false,
            message: "Phiên đăng nhập không hợp lệ.",
          });
          return;
        }

        const avatar = await UserAvatar.findOne({
          userId: new Types.ObjectId(userId),
        }).select("+data");

        if (!avatar) {
          res.status(404).json({
            success: false,
            message: "Bạn chưa có avatar.",
          });
          return;
        }

        res.setHeader(
          "Content-Type",
          avatar.contentType
        );

        res.setHeader(
          "Cache-Control",
          "private, no-store"
        );

        res.status(200).end(avatar.data);
      } catch (error) {
        console.error("Get avatar error:", error);

        res.status(500).json({
          success: false,
          message: "Không thể tải avatar.",
        });
      }
    }
  );

  // ======================================
  // 2. CẬP NHẬT AVATAR
  // ======================================
  router.put(
    "/avatar",
    authenticate,
    raw({
      type: "application/octet-stream",
      limit: "2mb",
    }),
    async (req, res) => {
      try {
        const userId = ensureUserId(req);

        if (!userId) {
          res.status(401).json({
            success: false,
            message: "Phiên đăng nhập không hợp lệ.",
          });
          return;
        }

        if (!Buffer.isBuffer(req.body)) {
          res.status(400).json({
            success: false,
            message: "Dữ liệu ảnh không hợp lệ.",
          });
          return;
        }

        const input = req.body as Buffer;

        if (
          input.length === 0 ||
          input.length > MAX_AVATAR_BYTES
        ) {
          res.status(400).json({
            success: false,
            message: "Avatar phải nhỏ hơn hoặc bằng 2 MB.",
          });
          return;
        }

        let output: Buffer;

        try {
          const metadata = await sharp(input, {
            limitInputPixels: 16000000,
            animated: false,
          }).metadata();

          if (
            !metadata.format ||
            !["jpeg", "png", "webp"].includes(
              metadata.format
            )
          ) {
            res.status(400).json({
              success: false,
              message:
                "Chỉ chấp nhận ảnh JPG, PNG hoặc WebP.",
            });
            return;
          }

          output = await sharp(input, {
            limitInputPixels: 16000000,
            animated: false,
          })
            .rotate()
            .resize(256, 256, {
              fit: "cover",
              position: "centre",
            })
            .jpeg({
              quality: 85,
            })
            .toBuffer();
        } catch {
          res.status(400).json({
            success: false,
            message:
              "Ảnh bị lỗi, không được hỗ trợ "
                + "hoặc có kích thước quá lớn.",
          });
          return;
        }

        await UserAvatar.findOneAndUpdate(
          {
            userId: new Types.ObjectId(userId),
          },
          {
            $set: {
              data: output,
              contentType: "image/jpeg",
            },
          },
          {
            upsert: true,
            new: true,
            runValidators: true,
          }
        );

        res.status(200).json({
          success: true,
          message: "Cập nhật avatar thành công.",
        });
      } catch (error) {
        console.error("Update avatar error:", error);

        res.status(500).json({
          success: false,
          message: "Không thể cập nhật avatar.",
        });
      }
    }
  );

  // ======================================
  // 3. XÓA AVATAR
  // ======================================
  router.delete(
    "/avatar",
    authenticate,
    async (req, res) => {
      try {
        const userId = ensureUserId(req);

        if (!userId) {
          res.status(401).json({
            success: false,
            message: "Phiên đăng nhập không hợp lệ.",
          });
          return;
        }

        await UserAvatar.deleteOne({
          userId: new Types.ObjectId(userId),
        });

        res.status(200).json({
          success: true,
          message: "Đã xóa avatar.",
        });
      } catch (error) {
        console.error("Delete avatar error:", error);

        res.status(500).json({
          success: false,
          message: "Không thể xóa avatar.",
        });
      }
    }
  );
}

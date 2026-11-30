
import type { Request, Response } from "express";
import { isValidObjectId } from "mongoose";

import { JobCategory } from "../models/jobCategory.model";

import {
  createCategorySchema,
  updateCategorySchema,
} from "../validators/jobCategory.validator";

// ========================================
// HÀM HỖ TRỢ
// ========================================

// Chuyển tên danh mục thành slug
const makeSlug = (name: string): string => {
  return name
    .replace(/đ/g, "d")
    .replace(/Đ/g, "D")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");
};

// Xử lý lỗi trùng chỉ mục MongoDB
const isDuplicateKeyError = (error: unknown): boolean => {
  return (
    typeof error === "object" &&
    error !== null &&
    "code" in error &&
    error.code === 11000
  );
};

// ========================================
// 1. LẤY DANH MỤC CÔNG KHAI
// ========================================

export const getCategories = async (
  _req: Request,
  res: Response
): Promise<void> => {
  try {
    const categories = await JobCategory.find({
      isActive: true,
    })
      .sort({ name: 1 })
      .lean();

    res.status(200).json({
      success: true,
      message: "Lấy danh sách danh mục thành công",
      data: {
        categories: categories.map((item) => ({
          id: String(item._id),
          name: item.name,
          slug: item.slug,
        })),
      },
    });
  } catch (error) {
    console.error("Get categories error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};

// ========================================
// 2. ADMIN XEM TẤT CẢ DANH MỤC
// ========================================

export const getAllCategories = async (
  _req: Request,
  res: Response
): Promise<void> => {
  try {
    const categories = await JobCategory.find()
      .sort({ name: 1 })
      .lean();

    res.status(200).json({
      success: true,
      data: {
        categories: categories.map((item) => ({
          id: String(item._id),
          name: item.name,
          slug: item.slug,
          isActive: item.isActive,
          createdAt: item.createdAt,
          updatedAt: item.updatedAt,
        })),
      },
    });
  } catch (error) {
    console.error("Get all categories error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};

// ========================================
// 3. ADMIN TẠO DANH MỤC
// ========================================

export const createCategory = async (
  req: Request,
  res: Response
): Promise<void> => {
  const result = createCategorySchema.safeParse(
    req.body
  );

  if (!result.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu danh mục không hợp lệ",
      errors: result.error.issues,
    });
    return;
  }

  const slug = makeSlug(result.data.name);

  if (!slug) {
    res.status(400).json({
      success: false,
      message: "Tên danh mục không thể tạo slug hợp lệ",
    });
    return;
  }

  try {
    const category = await JobCategory.create({
      name: result.data.name,
      slug,
      isActive: true,
    });

    res.status(201).json({
      success: true,
      message: "Tạo danh mục thành công",
      data: {
        category: {
          id: String(category._id),
          name: category.name,
          slug: category.slug,
          isActive: category.isActive,
        },
      },
    });
  } catch (error) {
    if (isDuplicateKeyError(error)) {
      res.status(409).json({
        success: false,
        message: "Danh mục đã tồn tại",
      });
      return;
    }

    console.error("Create category error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};

// ========================================
// 4. ADMIN CẬP NHẬT DANH MỤC
// ========================================

export const updateCategory = async (
  req: Request,
  res: Response
): Promise<void> => {
  const categoryId = req.params.id;

  if (
    typeof categoryId !== "string" ||
    !isValidObjectId(categoryId)
  ) {
    res.status(400).json({
      success: false,
      message: "ID danh mục không hợp lệ",
    });
    return;
  }

  const result = updateCategorySchema.safeParse(
    req.body
  );

  if (!result.success) {
    res.status(400).json({
      success: false,
      message: "Dữ liệu cập nhật không hợp lệ",
      errors: result.error.issues,
    });
    return;
  }

  const updateData: {
    name?: string;
    slug?: string;
    isActive?: boolean;
  } = {};

  if (result.data.name !== undefined) {
    updateData.name = result.data.name;
    updateData.slug = makeSlug(result.data.name);

    if (!updateData.slug) {
      res.status(400).json({
        success: false,
        message: "Tên danh mục không hợp lệ",
      });
      return;
    }
  }

  if (result.data.isActive !== undefined) {
    updateData.isActive = result.data.isActive;
  }

  try {
    const category = await JobCategory.findByIdAndUpdate(
      categoryId,
      { $set: updateData },
      {
        new: true,
        runValidators: true,
      }
    );

    if (!category) {
      res.status(404).json({
        success: false,
        message: "Không tìm thấy danh mục",
      });
      return;
    }

    res.status(200).json({
      success: true,
      message: "Cập nhật danh mục thành công",
      data: {
        category: {
          id: String(category._id),
          name: category.name,
          slug: category.slug,
          isActive: category.isActive,
        },
      },
    });
  } catch (error) {
    if (isDuplicateKeyError(error)) {
      res.status(409).json({
        success: false,
        message: "Tên danh mục đã tồn tại",
      });
      return;
    }

    console.error("Update category error:", error);

    res.status(500).json({
      success: false,
      message: "Lỗi máy chủ",
    });
  }
};


import "dotenv/config";
import mongoose from "mongoose";

import { connectDatabase } from "../config/database";
import { JobCategory } from "../models/jobCategory.model";

// Danh mục công việc ban đầu
const categories = [
  {
    name: "Công nghệ thông tin",
    slug: "cong-nghe-thong-tin",
  },
  {
    name: "Kinh doanh / Bán hàng",
    slug: "kinh-doanh-ban-hang",
  },
  {
    name: "Marketing / Truyền thông",
    slug: "marketing-truyen-thong",
  },
  {
    name: "Kế toán / Tài chính",
    slug: "ke-toan-tai-chinh",
  },
  {
    name: "Nhân sự",
    slug: "nhan-su",
  },
  {
    name: "Thiết kế",
    slug: "thiet-ke",
  },
];

// Chương trình thêm dữ liệu mẫu
const seedCategories = async (): Promise<void> => {
  try {
    await connectDatabase();

    for (const category of categories) {
      await JobCategory.updateOne(
        {
          slug: category.slug,
        },
        {
          $setOnInsert: {
            name: category.name,
            slug: category.slug,
            isActive: true,
          },
        },
        {
          upsert: true,
        }
      );
    }

    console.log("✅ Khởi tạo danh mục thành công!");
    console.log(`📂 Đã kiểm tra ${categories.length} danh mục.`);
  } catch (error) {
    console.error("❌ Lỗi tạo danh mục:", error);
    process.exitCode = 1;
  } finally {
    await mongoose.disconnect();
  }
};

void seedCategories();

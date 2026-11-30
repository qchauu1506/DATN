
import type { Request, Response } from "express";

import {
  getAdminDashboard,
} from "../services/adminDashboard.service";

export const dashboard = async (
  _req: Request,
  res: Response
): Promise<void> => {
  try {
    const data = await getAdminDashboard();

    res.status(200).json({
      success: true,
      message: "Lấy thống kê hệ thống thành công",
      data,
    });
  } catch (error) {
    console.error("Admin dashboard error:", error);

    res.status(500).json({
      success: false,
      message: "Không thể lấy dữ liệu thống kê",
    });
  }
};

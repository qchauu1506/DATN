
import "dotenv/config";
import app from "./app";
import { connectDatabase } from "./config/database";

const PORT = Number(process.env.PORT) || 5000;

const startServer = async (): Promise<void> => {
  try {
    // Kết nối MongoDB trước khi chạy server
    await connectDatabase();

    // Khởi động Express server
    app.listen(PORT, "0.0.0.0", () => {
      console.log("--------------------------------");
      console.log("🚀 Recruitment Backend Started!");
      console.log(`🌐 Server: http://localhost:${PORT}`);
      console.log("--------------------------------");
    });
  } catch (error) {
    console.error(
      "❌ Không thể khởi động backend:",
      error instanceof Error ? error.message : error
    );

    process.exit(1);
  }
};

void startServer();

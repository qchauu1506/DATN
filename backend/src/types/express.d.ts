
import type {
  UserRole,
  UserStatus,
} from "../models/user.model";

// Thông tin tài khoản sau khi xác thực
export interface AuthUser {
  id: string;
  fullName: string;
  email: string;
  role: UserRole;
  status: UserStatus;
}

// Mở rộng kiểu Request của Express
declare global {
  namespace Express {
    interface Request {
      authUser?: AuthUser;
    }
  }
}

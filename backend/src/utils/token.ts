
import jwt from "jsonwebtoken";

export const getJwtSecret = (): string => {
  const secret = process.env.JWT_SECRET;

  if (!secret || Buffer.byteLength(secret, "utf8") < 32) {
    throw new Error(
      "JWT_SECRET phải có ít nhất 32 byte"
    );
  }

  return secret;
};

export const createAccessToken = (
  userId: string,
  tokenVersion: number
): string => {
  return jwt.sign(
    { tokenVersion },
    getJwtSecret(),
    {
      algorithm: "HS256",
      subject: userId,
      issuer: "recruitment-app",
      audience: "recruitment-client",
      expiresIn: "1h",
    }
  );
};

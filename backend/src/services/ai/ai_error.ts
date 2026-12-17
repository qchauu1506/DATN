export class AIError extends Error {
  constructor(public readonly statusCode: number, message: string) {
    super(message); this.name = "AIError";
  }
}

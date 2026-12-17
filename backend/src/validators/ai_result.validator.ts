
import { z } from "zod";

// ======================================
// 1. COMMON SCHEMAS
// ======================================

const scoreSchema = z
  .number()
  .finite()
  .min(0)
  .max(100);

const textSchema = z
  .string()
  .trim()
  .min(1)
  .max(5000);

const shortTextSchema = z
  .string()
  .trim()
  .min(1)
  .max(1500);

const textListSchema = z
  .array(shortTextSchema)
  .max(20);

// ======================================
// 2. CV - JD MATCHING RESULT
// ======================================

export const matchingResultSchema =
  z.object({
    score: scoreSchema,

    matchedCriteria: textListSchema,

    experienceAnalysis: textSchema,

    strengths: textListSchema,

    missingSkills: textListSchema,

    recommendations: textListSchema,
  }).strict();

// ======================================
// 3. INTERVIEW QUESTION
// ======================================

const questionSchema = z.object({
  questionNo: z
    .number()
    .int()
    .min(1)
    .max(5),

  question: shortTextSchema,

  focus: shortTextSchema,

  expectedPoints: z
    .array(shortTextSchema)
    .min(1)
    .max(8),
}).strict();

const recruiterQuestionSchema =
  questionSchema.extend({
    suggestedAnswer: textSchema,
  });

// ======================================
// 4. VALIDATE QUESTION ORDER
// ======================================

const normalizeQuestion = (
  text: string
): string => {
  return text
    .normalize("NFC")
    .trim()
    .toLowerCase()
    .replace(/[?!.,;:]+$/g, "")
    .replace(/\s+/g, " ");
};

const validateQuestions = (
  questions: Array<{
    questionNo: number;
    question: string;
  }>
): boolean => {
  const numbers = questions.map(
    (item) => item.questionNo
  );

  const texts = questions.map(
    (item) => normalizeQuestion(
      item.question
    )
  );

  return (
    numbers.every(
      (number, index) =>
        number === index + 1
    ) &&
    new Set(texts).size === 5
  );
};

// ======================================
// 5. CANDIDATE QUESTIONS
// ======================================

export const practiceQuestionsSchema =
  z.object({
    questions: z
      .array(questionSchema)
      .length(5)
      .refine(
        validateQuestions,
        "Bộ câu hỏi bị trùng hoặc sai thứ tự"
      ),
  }).strict();

// ======================================
// 6. RECRUITER QUESTIONS
// ======================================

export const preparationQuestionsSchema =
  z.object({
    questions: z
      .array(recruiterQuestionSchema)
      .length(5)
      .refine(
        validateQuestions,
        "Bộ câu hỏi bị trùng hoặc sai thứ tự"
      ),
  }).strict();

// ======================================
// 7. INTERVIEW EVALUATION
// ======================================

export const questionEvaluationSchema =
  z.object({
    questionNo: z
      .number()
      .int()
      .min(1)
      .max(5),

    score: scoreSchema,

    feedback: textSchema,

    strengths: textListSchema,

    improvements: textListSchema,

    suggestedAnswer: textSchema,
  }).strict();

export const interviewEvaluationSchema =
  z.object({
    overallFeedback: textSchema,

    evaluations: z
      .array(questionEvaluationSchema)
      .length(5)
      .refine(
        (items) =>
          items.every(
            (item, index) =>
              item.questionNo === index + 1
          ),
        "Kết quả chấm bài không đủ 5 câu"
      ),
  }).strict();

// ======================================
// 8. TYPES
// ======================================

export type MatchingResult =
  z.infer<typeof matchingResultSchema>;

export type PracticeQuestionsResult =
  z.infer<typeof practiceQuestionsSchema>;

export type PreparationQuestionsResult =
  z.infer<typeof preparationQuestionsSchema>;

export type InterviewEvaluationResult =
  z.infer<typeof interviewEvaluationSchema>;

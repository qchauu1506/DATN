
import { randomUUID } from "node:crypto";

import type {
  HydratedDocument,
  QueryFilter,
} from "mongoose";
import {
  AIInterview,
  type IAIInterview,
  type AIInterviewType,
} from "../../models/ai-interview.model";

import { AIError } from "./ai_error";

import {
  generateGeminiJSON,
} from "./gemini.service";

import {
  INTERVIEW_PROMPT_VERSION,
  PRACTICE_QUESTIONS_PROMPT,
  PREPARATION_QUESTIONS_PROMPT,
  INTERVIEW_EVALUATION_PROMPT,
} from "./ai_prompts";

import {
  practiceQuestionsSchema,
  preparationQuestionsSchema,
  interviewEvaluationSchema,
} from "../../validators/ai_result.validator";

import {
  getCandidateAIContext,
  getRecruiterAIContext,
  requireRecruiterApplication,
  requireObjectId,
  type AIContext,
  type CandidateAIInput,
  type RecruiterAIInput,
} from "./ai_context.service";
import { getTrainedModelConfig } from "../../config/ai.config";
// ======================================
// 1. TYPES AND CONSTANTS
// ======================================

type InterviewDocument =
  HydratedDocument<IAIInterview>;

export interface StartPracticeInput
  extends CandidateAIInput {
  forceNew?: boolean;
}

export interface StartPreparationInput
  extends RecruiterAIInput {
  forceNew?: boolean;
}

export interface InterviewAnswerInput {
  questionNo: number;
  answer: string;
}

const QUESTION_COUNT = 5;

const MAX_ANSWER_LENGTH = 4000;

const RECENT_SESSION_LIMIT = 5;

const EVALUATION_TIMEOUT_MS =
  5 * 60 * 1000;

const AI_DISCLAIMER =
  "Kết quả AI chỉ mang tính tham khảo, " +
  "hỗ trợ luyện tập và chuẩn bị phỏng vấn.";

const activeGenerations = new Map<
  string,
  Promise<InterviewDocument>
>();

// ======================================
// 2. NORMALIZE QUESTION
// ======================================

const normalizeQuestion = (
  value: string
): string => {
  return value
    .normalize("NFC")
    .trim()
    .toLowerCase()
    .replace(/[?!.,;:]+$/g, "")
    .replace(/\s+/g, " ");
};

// ======================================
// 3. FORMAT INTERVIEW RESPONSE
// ======================================

const formatInterview = (
  record: InterviewDocument
) => {
  const isPreparation =
    record.type === "preparation";

  const isCompleted =
    record.status === "completed";

  return {
    id: String(record._id),

    type: record.type,

    jobId: String(record.jobId),
    jobTitle: record.jobTitle,

    cvId: record.cvId
      ? String(record.cvId)
      : null,

    applicationId: record.applicationId
      ? String(record.applicationId)
      : null,

    cvName: record.cvName ?? null,
    cvSource: record.cvSource,

    status: record.status,

    questionCount:
      record.questions.length,

    answeredCount:
      isPreparation
        ? 0
        : record.questions.filter(
            (item) =>
              Boolean(item.answer?.trim())
          ).length,

    questions: record.questions.map(
      (item) => ({
        questionNo: item.questionNo,

        question: item.question,

        ...(isPreparation
          ? {
              focus: item.focus,

              expectedPoints:
                item.expectedPoints,

              suggestedAnswer:
                item.suggestedAnswer ?? "",
            }
          : {
              answer: item.answer ?? "",

              ...(isCompleted &&
              item.evaluation
                ? {
                    evaluation: {
                      score:
                        item.evaluation.score,

                      feedback:
                        item.evaluation.feedback,

                      strengths:
                        item.evaluation.strengths,

                      improvements:
                        item.evaluation.improvements,

                      suggestedAnswer:
                        item.evaluation.suggestedAnswer,
                    },
                  }
                : {}),
            }),
      })
    ),

    overallScore:
      !isPreparation && isCompleted
        ? record.overallScore ?? null
        : null,

    overallFeedback:
      !isPreparation && isCompleted
        ? record.overallFeedback ?? null
        : null,

    provider: "gemini" as const,

    model: record.model,

    evaluationModel:
      record.evaluationModel ?? null,

    createdAt: record.createdAt,
    updatedAt: record.updatedAt,

    completedAt:
      record.completedAt ?? null,

    disclaimer: AI_DISCLAIMER,
  };
};

// ======================================
// 4. BUILD SESSION FILTER
// ======================================

const buildSessionFilter = (
  context: AIContext,
  type: AIInterviewType
): QueryFilter<IAIInterview> => {
  const filter: QueryFilter<IAIInterview> = {
    userId: context.userId,

    type,

    jobId: context.jobId,

    jdHash: context.jdHash,

    cvHash: context.cvHash ?? null,

    promptVersion:
      INTERVIEW_PROMPT_VERSION,
  };

  if (type === "preparation") {
    filter.applicationId =
      context.applicationId;
  }

  return filter;
};

// ======================================
// 5. GET PREVIOUS QUESTIONS
// ======================================

const getPreviousQuestions = async (
  context: AIContext,
  type: AIInterviewType
): Promise<string[]> => {
  const filter: QueryFilter<IAIInterview> = {
    userId: context.userId,

    type,

    jobId: context.jobId,
  };

  if (type === "preparation") {
    filter.applicationId =
      context.applicationId;
  }

  const records =
    await AIInterview.find(filter)
      .sort({
        createdAt: -1,
        _id: -1,
      })
      .limit(RECENT_SESSION_LIMIT)
      .select("questions.question")
      .lean();

  const questions = records.flatMap(
    (record) =>
      record.questions.map(
        (item) => item.question
      )
  );

  return Array.from(
    new Set(questions)
  ).slice(0, 25);
};

// ======================================
// 6. CHECK PREVIOUS QUESTION DUPLICATES
// ======================================

const validateNewQuestions = (
  questions: Array<{
    question: string;
  }>,
  previousQuestions: string[]
): void => {
  const oldQuestions = new Set(
    previousQuestions.map(
      normalizeQuestion
    )
  );

  const hasDuplicate = questions.some(
    (item) =>
      oldQuestions.has(
        normalizeQuestion(item.question)
      )
  );

  if (hasDuplicate) {
    throw new AIError(
      502,
      "Bộ câu hỏi AI tạo ra bị trùng " +
        "với câu hỏi trước đó. " +
        "Vui lòng thử tạo lại."
    );
  }
};

// ======================================
// 7. FIND REUSABLE SESSION
// ======================================

const findReusableSession = async (
  context: AIContext,
  type: AIInterviewType
): Promise<InterviewDocument | null> => {
  const filter = buildSessionFilter(
    context,
    type
  );

  if (type === "practice") {
    filter.status = {
      $in: [
        "in_progress",
        "evaluating",
      ],
    };
  } else {
    filter.status = "completed";
  }

  return AIInterview.findOne(filter)
    .sort({
      createdAt: -1,
      _id: -1,
    });
};

// ======================================
// 8. GENERATE AND SAVE QUESTIONS
// ======================================

const generateAndSaveSession = async (
  context: AIContext,
  type: AIInterviewType
): Promise<InterviewDocument> => {
  const previousQuestions =
    await getPreviousQuestions(
      context,
      type
    );

  const payload = {
    jd: context.jdText,

    cv: context.cvText ?? null,

    previousQuestions,

    sessionToken: randomUUID(),
  };

  const options = {
    temperature: 0.8,
    maxOutputTokens: 8192,
  };

  const response =
    type === "practice"
      ? await generateGeminiJSON(
          PRACTICE_QUESTIONS_PROMPT,
          payload,
          practiceQuestionsSchema,
          options
        )
      : await generateGeminiJSON(
          PREPARATION_QUESTIONS_PROMPT,
          payload,
          preparationQuestionsSchema,
          options
        );

  validateNewQuestions(
    response.data.questions,
    previousQuestions
  );

  // Kiểm tra lại quyền nhà tuyển dụng
  // trước khi lưu dữ liệu.
  if (type === "preparation") {
    if (!context.applicationId) {
      throw new AIError(
        400,
        "Thiếu hồ sơ ứng tuyển"
      );
    }

    await requireRecruiterApplication(
      String(context.userId),
      String(context.applicationId)
    );
  }

  const isPreparation =
    type === "preparation";

  return AIInterview.create({
    userId: context.userId,

    type,

    jobId: context.jobId,
    jobTitle: context.jobTitle,

    cvId: context.cvId,

    applicationId:
      context.applicationId,

    cvName: context.cvName,
    cvSource: context.cvSource,

    cvHash: context.cvHash,
    jdHash: context.jdHash,

    questions:
      response.data.questions,

    status: isPreparation
      ? "completed"
      : "in_progress",

    completedAt: isPreparation
      ? new Date()
      : undefined,

    model: response.model,

    promptVersion:
      INTERVIEW_PROMPT_VERSION,
  });
};

// ======================================
// 9. GET OR CREATE SESSION
// ======================================

const getOrCreateSession = async (
  context: AIContext,
  type: AIInterviewType,
  forceNew = false
) => {
  if (!forceNew) {
    const existing =
      await findReusableSession(
        context,
        type
      );

    if (existing) {
      return {
        success: true,

        cached: true,

        message:
          "Đã có bộ câu hỏi phỏng vấn",

        data: formatInterview(existing),
      };
    }
  }

  const requestKey = JSON.stringify(
    buildSessionFilter(context, type)
  );

  const running =
    activeGenerations.get(requestKey);

  // Ngăn bấm tạo nhiều lần liên tiếp
  // trong khi AI đang xử lý.
  if (running) {
    const record = await running;

    return {
      success: true,

      cached: false,

      reusedRequest: true,

      message:
        "Đã tạo bộ câu hỏi phỏng vấn",

      data: formatInterview(record),
    };
  }

  const task = (async () => {
    if (!forceNew) {
      const existing =
        await findReusableSession(
          context,
          type
        );

      if (existing) {
        return existing;
      }
    }

    return generateAndSaveSession(
      context,
      type
    );
  })();

  activeGenerations.set(
    requestKey,
    task
  );

  try {
    const record = await task;

    return {
      success: true,

      cached: false,

      reusedRequest: false,

      message:
        "Tạo bộ câu hỏi thành công",

      data: formatInterview(record),
    };
  } finally {
    if (
      activeGenerations.get(requestKey)
        === task
    ) {
      activeGenerations.delete(
        requestKey
      );
    }
  }
};

// ======================================
// 10. START CANDIDATE PRACTICE
// ======================================

export const startCandidatePractice =
  async (
    candidateId: string,
    input: StartPracticeInput,
    file?: Express.Multer.File
  ) => {
    const context =
      await getCandidateAIContext(
        candidateId,
        input,
        file,

        // Interview không bắt buộc CV.
        false
      );

    return getOrCreateSession(
      context,
      "practice",
      input.forceNew === true
    );
  };

// ======================================
// 11. START RECRUITER PREPARATION
// ======================================

export const startRecruiterPreparation =
  async (
    recruiterId: string,
    input: StartPreparationInput
  ) => {
    const context =
      await getRecruiterAIContext(
        recruiterId,
        input
      );

    return getOrCreateSession(
      context,
      "preparation",
      input.forceNew === true
    );
  };

// ======================================
// 12. FIND OWN PRACTICE SESSION
// ======================================

const requireCandidatePractice =
  async (
    candidateId: string,
    interviewId: string
  ): Promise<InterviewDocument> => {
    const record =
      await AIInterview.findOne({
        _id: requireObjectId(
          interviewId,
          "ID phiên phỏng vấn"
        ),

        userId: requireObjectId(
          candidateId,
          "ID ứng viên"
        ),

        type: "practice",
      });

    if (!record) {
      throw new AIError(
        404,
        "Không tìm thấy bài luyện phỏng vấn"
      );
    }

    return record;
  };

// ======================================
// 13. VALIDATE ANSWERS
// ======================================

const validateAnswers = (
  answers: InterviewAnswerInput[],
  requireAll = false
): InterviewAnswerInput[] => {
  if (!Array.isArray(answers)) {
    throw new AIError(
      400,
      "Danh sách câu trả lời không hợp lệ"
    );
  }

  if (
    answers.length < 1 ||
    answers.length > QUESTION_COUNT
  ) {
    throw new AIError(
      400,
      "Số lượng câu trả lời không hợp lệ"
    );
  }

  if (
    requireAll &&
    answers.length !== QUESTION_COUNT
  ) {
    throw new AIError(
      400,
      "Bài phỏng vấn phải có đủ 5 câu trả lời"
    );
  }

  const numbers = new Set<number>();

  const normalized = answers.map(
    (item) => {
      if (
        !item ||
        !Number.isInteger(
          item.questionNo
        ) ||
        item.questionNo < 1 ||
        item.questionNo > QUESTION_COUNT
      ) {
        throw new AIError(
          400,
          "Số thứ tự câu hỏi không hợp lệ"
        );
      }

      if (numbers.has(item.questionNo)) {
        throw new AIError(
          400,
          "Câu trả lời bị trùng số thứ tự"
        );
      }

      numbers.add(item.questionNo);

      if (typeof item.answer !== "string") {
        throw new AIError(
          400,
          "Nội dung câu trả lời không hợp lệ"
        );
      }

      const answer = item.answer.trim();

      if (
        answer.length > MAX_ANSWER_LENGTH
      ) {
        throw new AIError(
          400,
          `Câu ${item.questionNo} vượt quá ` +
            "4000 ký tự"
        );
      }

      return {
        questionNo: item.questionNo,
        answer,
      };
    }
  );

  return normalized.sort(
    (a, b) =>
      a.questionNo - b.questionNo
  );
};

// ======================================
// 14. SAVE DRAFT ANSWERS
// ======================================

export const savePracticeAnswers =
  async (
    candidateId: string,
    interviewId: string,
    answers: InterviewAnswerInput[]
  ) => {
    const normalized =
      validateAnswers(answers);

    const record =
      await requireCandidatePractice(
        candidateId,
        interviewId
      );

    if (
      record.status !== "in_progress"
    ) {
      throw new AIError(
        409,
        "Không thể chỉnh sửa bài đang chấm " +
          "hoặc đã hoàn thành"
      );
    }

    const updates: Record<
      string,
      string
    > = {};

    for (const item of normalized) {
      const index =
        record.questions.findIndex(
          (question) =>
            question.questionNo ===
            item.questionNo
        );

      if (index < 0) {
        throw new AIError(
          400,
          "Không tìm thấy câu hỏi"
        );
      }

      updates[
        `questions.${index}.answer`
      ] = item.answer;
    }

    const updated =
      await AIInterview.findOneAndUpdate(
        {
          _id: record._id,

          userId: record.userId,

          type: "practice",

          status: "in_progress",
        },
        {
          $set: updates,
        },
        {
          new: true,
          runValidators: true,
        }
      );

    if (!updated) {
      throw new AIError(
        409,
        "Trạng thái bài luyện tập đã thay đổi"
      );
    }

    return {
      success: true,

      message: "Đã lưu câu trả lời",

      data: formatInterview(updated),
    };
  };

// ======================================
// 15. CHECK EMPTY OR NON-ANSWER
// ======================================

const NON_ANSWERS = new Set([
  "",
  "ok",
  "okay",
  "idk",
  "không biết",
  "em không biết",
  "tôi không biết",
  "mình không biết",
  "không rõ",
  "chưa biết",
  "bỏ qua",
  "skip",
  "no idea",
  "i don't know",
  "i dont know",
  "i do not know",
  "n/a",
]);

const isNonAnswer = (
  answer: string
): boolean => {
  const normalized = answer
    .normalize("NFC")
    .toLowerCase()
    .trim()
    .replace(
      /^[\s.,!?;:"'…]+|[\s.,!?;:"'…]+$/g,
      ""
    )
    .replace(/\s+/g, " ");

  return NON_ANSWERS.has(normalized);
};

// ======================================
// 16. CALCULATE OVERALL SCORE
// ======================================

const calculateOverallScore = (
  scores: number[]
): number => {
  const total = scores.reduce(
    (sum, score) => sum + score,
    0
  );

  return Math.round(
    (total / QUESTION_COUNT) * 100
  ) / 100;
};

// ======================================
// 17. SUBMIT AND EVALUATE PRACTICE
// ======================================

export const submitCandidatePractice =
  async (
    candidateId: string,
    interviewId: string,
    answers: InterviewAnswerInput[]
  ) => {
    const record =
      await requireCandidatePractice(
        candidateId,
        interviewId
      );

    // Nếu đã chấm thì trả kết quả cũ.
    if (record.status === "completed") {
      return {
        success: true,

        cached: true,

        message:
          "Bài phỏng vấn đã được chấm điểm",

        data: formatInterview(record),
      };
    }

    const normalized =
      validateAnswers(answers, true);

    const evaluationStartedAt =
      new Date();

    const expiredBefore = new Date(
      Date.now() -
        EVALUATION_TIMEOUT_MS
    );

    const answerUpdates: Record<
      string,
      string
    > = {};

    for (const item of normalized) {
      const index =
        record.questions.findIndex(
          (question) =>
            question.questionNo ===
            item.questionNo
        );

      if (index < 0) {
        throw new AIError(
          400,
          "Không tìm thấy câu hỏi"
        );
      }

      answerUpdates[
        `questions.${index}.answer`
      ] = item.answer;
    }

    // Khóa phiên chấm điểm bằng thao tác
    // cập nhật nguyên tử trong MongoDB.
    const locked =
      await AIInterview.findOneAndUpdate(
        {
          _id: record._id,

          userId: record.userId,

          type: "practice",

          $or: [
            {
              status: "in_progress",
            },
            {
              status: "evaluating",

              evaluationStartedAt: {
                $lte: expiredBefore,
              },
            },
          ],
        },
        {
          $set: {
            ...answerUpdates,

            status: "evaluating",

            evaluationStartedAt,
          },
        },
        {
          new: true,
          runValidators: true,
        }
      );

    if (!locked) {
      const latest =
        await requireCandidatePractice(
          candidateId,
          interviewId
        );

      if (
        latest.status === "completed"
      ) {
        return {
          success: true,

          cached: true,

          message:
            "Bài phỏng vấn đã được chấm điểm",

          data: formatInterview(latest),
        };
      }

      throw new AIError(
        409,
        "Bài phỏng vấn đang được chấm điểm. " +
          "Vui lòng chờ trong giây lát."
      );
    }

    try {
      const questions =
        locked.questions.map(
          (item) => ({
            questionNo:
              item.questionNo,

            question:
              item.question,

            focus:
              item.focus,

            expectedPoints:
              item.expectedPoints,

            answer:
              item.answer ?? "",
          })
        );

      // Chỉ gửi câu hỏi, rubric và câu
      // trả lời. Không gửi lại toàn bộ CV.
      const response =
        await generateGeminiJSON(
          INTERVIEW_EVALUATION_PROMPT,
          {
            jobTitle: locked.jobTitle,

            questions,
          },
          interviewEvaluationSchema,
          {
            temperature: 0,

            seed: 42,

            maxOutputTokens: 8192,
          }
        );

      const evaluationMap = new Map(
        response.data.evaluations.map(
          (item) => [
            item.questionNo,
            item,
          ]
        )
      );

      let adjustedByBackend = false;

      const evaluatedQuestions =
        questions.map((item) => {
          const evaluation =
            evaluationMap.get(
              item.questionNo
            );

          if (!evaluation) {
            throw new AIError(
              502,
              "AI trả thiếu kết quả chấm điểm"
            );
          }

          const noAnswer =
            isNonAnswer(item.answer);

          if (
            noAnswer &&
            evaluation.score !== 0
          ) {
            adjustedByBackend = true;
          }

          return {
            ...item,

            evaluation: {
              score: noAnswer
                ? 0
                : evaluation.score,

              feedback: noAnswer
                ? "Câu trả lời chưa cung cấp " +
                  "nội dung để đánh giá."
                : evaluation.feedback,

              strengths: noAnswer
                ? []
                : evaluation.strengths,

              improvements: noAnswer
                ? [
                    "Cần trả lời trực tiếp " +
                    "vào trọng tâm câu hỏi.",
                    "Bổ sung kiến thức hoặc " +
                    "lập luận phù hợp.",
                  ]
                : evaluation.improvements,

              suggestedAnswer:
                evaluation.suggestedAnswer,
            },
          };
        });

      const overallScore =
        calculateOverallScore(
          evaluatedQuestions.map(
            (item) =>
              item.evaluation.score
          )
        );

      const noAnswerCount =
        questions.filter(
          (item) =>
            isNonAnswer(item.answer)
        ).length;

      let overallFeedback =
        response.data.overallFeedback;

      if (
        noAnswerCount === QUESTION_COUNT
      ) {
        overallFeedback =
          "Bạn chưa cung cấp nội dung trả lời " +
          "cho cả 5 câu hỏi. Hãy tham khảo " +
          "gợi ý trả lời và luyện tập lại.";
      } else if (adjustedByBackend) {
        overallFeedback =
          `Có ${noAnswerCount}/5 câu ` +
          "chưa có nội dung trả lời phù hợp. " +
          "Các câu này được tính 0 điểm. " +
          "Hãy xem nhận xét từng câu để " +
          "xác định kiến thức cần cải thiện.";
      }

      // Chỉ tiến trình sở hữu khóa hiện tại
      // mới được lưu kết quả.
      const completed =
        await AIInterview.findOneAndUpdate(
          {
            _id: locked._id,

            userId: locked.userId,

            status: "evaluating",

            evaluationStartedAt,
          },
          {
            $set: {
              questions:
                evaluatedQuestions,

              overallScore,

              overallFeedback,

              evaluationModel:
                response.model,

              status: "completed",

              completedAt: new Date(),
            },

            $unset: {
              evaluationStartedAt: 1,
            },
          },
          {
            new: true,
            runValidators: true,
          }
        );

      if (!completed) {
        throw new AIError(
          409,
          "Phiên chấm điểm đã thay đổi. " +
            "Vui lòng mở lại bài luyện tập."
        );
      }

      return {
        success: true,

        cached: false,

        message:
          "Chấm điểm phỏng vấn thành công",

        data: formatInterview(completed),
      };
    } catch (error) {
      // Nếu Gemini lỗi, trả bài về trạng thái
      // đang luyện. Không làm mất câu trả lời.
      await AIInterview.updateOne(
        {
          _id: locked._id,

          userId: locked.userId,

          status: "evaluating",

          evaluationStartedAt,
        },
        {
          $set: {
            status: "in_progress",
          },

          $unset: {
            evaluationStartedAt: 1,
          },
        }
      ).catch(() => {
        console.warn(
          "[AI] Unable to release evaluation lock"
        );
      });

      throw error;
    }
  };

// ======================================
// 18. PAGINATION
// ======================================

const normalizePagination = (
  page = 1,
  limit = 20
) => {
  const safePage =
    Number.isSafeInteger(page)
      ? Math.min(
          10000,
          Math.max(1, page)
        )
      : 1;

  const safeLimit =
    Number.isSafeInteger(limit)
      ? Math.min(
          50,
          Math.max(1, limit)
        )
      : 20;

  return {
    page: safePage,

    limit: safeLimit,

    skip:
      (safePage - 1) * safeLimit,
  };
};

// ======================================
// 19. FORMAT HISTORY ITEM
// ======================================

const formatHistoryItem = (
  record: InterviewDocument
) => ({
  id: String(record._id),

  type: record.type,

  jobId: String(record.jobId),

  jobTitle: record.jobTitle,

  cvName: record.cvName ?? null,

  cvSource: record.cvSource,

  status: record.status,

  questionCount:
    record.questions.length,

  answeredCount:
    record.type === "practice"
      ? record.questions.filter(
          (item) =>
            Boolean(item.answer?.trim())
        ).length
      : 0,

  overallScore:
    record.overallScore ?? null,

  createdAt: record.createdAt,

  updatedAt: record.updatedAt,

  completedAt:
    record.completedAt ?? null,
});

// ======================================
// 20. QUERY HISTORY
// ======================================

const queryHistory = async (
  filter: QueryFilter<IAIInterview>,
  page = 1,
  limit = 20
) => {
  const pagination =
    normalizePagination(
      page,
      limit
    );

  const [records, total] =
    await Promise.all([
      AIInterview.find(filter)
        .sort({
          createdAt: -1,
          _id: -1,
        })
        .skip(pagination.skip)
        .limit(pagination.limit),

      AIInterview.countDocuments(filter),
    ]);

  return {
    success: true,

    data: records.map(
      formatHistoryItem
    ),

    pagination: {
      page: pagination.page,

      limit: pagination.limit,

      total,

      totalPages: Math.ceil(
        total / pagination.limit
      ),
    },
  };
};

// ======================================
// 21. CANDIDATE HISTORY
// ======================================

export const getCandidatePracticeHistory =
  async (
    candidateId: string,
    jobId?: string,
    page = 1,
    limit = 20
  ) => {
    const filter: QueryFilter<IAIInterview> = {
      userId: requireObjectId(
        candidateId,
        "ID ứng viên"
      ),

      type: "practice",
    };

    if (jobId) {
      filter.jobId = requireObjectId(
        jobId,
        "ID công việc"
      );
    }

    return queryHistory(
      filter,
      page,
      limit
    );
  };

// ======================================
// 22. RECRUITER HISTORY
// ======================================

export const getRecruiterPreparationHistory =
  async (
    recruiterId: string,
    applicationId: string,
    page = 1,
    limit = 20
  ) => {
    const {
      userId,
      application,
      job,
    } = await requireRecruiterApplication(
      recruiterId,
      applicationId
    );

    return queryHistory(
      {
        userId,

        type: "preparation",

        applicationId:
          application._id,

        jobId: job._id,
      },
      page,
      limit
    );
  };

// ======================================
// 23. GET INTERVIEW DETAIL
// ======================================

export const getAIInterviewDetail =
  async (
    userId: string,
    role: "candidate" | "recruiter",
    interviewId: string
  ) => {
    const type: AIInterviewType =
      role === "candidate"
        ? "practice"
        : "preparation";

    const record =
      await AIInterview.findOne({
        _id: requireObjectId(
          interviewId,
          "ID phiên phỏng vấn"
        ),

        userId: requireObjectId(
          userId,
          "ID người dùng"
        ),

        type,
      });

    if (!record) {
      throw new AIError(
        404,
        "Không tìm thấy phiên phỏng vấn"
      );
    }

    if (role === "recruiter") {
      if (!record.applicationId) {
        throw new AIError(
          404,
          "Không tìm thấy hồ sơ ứng tuyển"
        );
      }

      const { job } =
        await requireRecruiterApplication(
          userId,
          String(record.applicationId)
        );

      if (
        String(job._id) !==
        String(record.jobId)
      ) {
        throw new AIError(
          404,
          "Không tìm thấy phiên phỏng vấn"
        );
      }
    }

    return {
      success: true,

      data: formatInterview(record),
    };
  };
export { getTrainedModelConfig };

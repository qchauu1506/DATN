
import { z } from "zod";

// ======================================
// 1. POSTER OPTIONS
// ======================================

export const posterLanguageSchema = z.enum([
  "auto",
  "vi",
  "en",
]);

export const posterStyleSchema = z.enum([
  "auto",
  "tech",
  "corporate",
  "hospitality",
  "retail",
  "creative",
]);

export const resolvedPosterStyleSchema = z.enum([
  "tech",
  "corporate",
  "hospitality",
  "retail",
  "creative",
]);

export const posterRatioSchema = z.enum([
  "1:1",
  "4:5",
  "9:16",
  "16:9",
]);

// ======================================
// 2. JOB DRAFT
// ======================================

export const posterJobSchema = z
  .object({
    title: z
      .string()
      .trim()
      .min(1, "Vui lòng nhập vị trí tuyển dụng")
      .max(200),

    description: z
      .string()
      .trim()
      .max(15000)
      .default(""),

    requirements: z
      .string()
      .trim()
      .max(15000)
      .default(""),

    benefits: z
      .string()
      .trim()
      .max(10000)
      .default(""),

    location: z
      .string()
      .trim()
      .max(300)
      .default(""),

    salaryMin: z
      .number()
      .finite()
      .nonnegative()
      .nullable()
      .optional(),

    salaryMax: z
      .number()
      .finite()
      .nonnegative()
      .nullable()
      .optional(),

    salaryNegotiable: z
      .boolean()
      .default(false),

    hiringCount: z
      .number()
      .int()
      .positive()
      .optional(),

    employmentType: z
      .enum([
        "full_time",
        "part_time",
        "internship",
        "contract",
      ])
      .optional(),

    workplaceType: z
      .enum([
        "onsite",
        "hybrid",
        "remote",
      ])
      .optional(),

    experienceLevel: z
      .enum([
        "intern",
        "fresher",
        "junior",
        "mid",
        "senior",
      ])
      .optional(),
  })
  .strict()
  .refine(
    (job) =>
      job.salaryMin == null ||
      job.salaryMax == null ||
      job.salaryMax >= job.salaryMin,
    {
      message:
        "Mức lương tối đa không được nhỏ hơn mức lương tối thiểu",

      path: ["salaryMax"],
    }
  );

// ======================================
// 3. GENERATE POSTER REQUEST
// ======================================

export const generatePosterSchema = z
  .object({
    job: posterJobSchema,

    language:
      posterLanguageSchema.default("vi"),

    style:
      posterStyleSchema.default("auto"),

    ratio:
      posterRatioSchema.default("4:5"),
  })
  .strict();

// ======================================
// 4. AI GENERATED CONTENT
// ======================================

const posterBulletSchema = z
  .string()
  .trim()
  .min(1)
  .max(120);

export const posterContentSchema = z
  .object({
    language: z.enum(["vi", "en"]),

    style: resolvedPosterStyleSchema,

    headline: z
      .string()
      .trim()
      .min(1)
      .max(60),

    jobTitle: z
      .string()
      .trim()
      .min(1)
      .max(120),

    requirements: z
      .array(posterBulletSchema)
      .max(4),

    benefits: z
      .array(posterBulletSchema)
      .max(4),

    location: z
      .string()
      .trim()
      .max(150),

    employmentLabel: z
      .string()
      .trim()
      .max(60),

    callToAction: z
      .string()
      .trim()
      .min(1)
      .max(60),
  })
  .strict();

// ======================================
// 5. COLOR VALIDATION
// ======================================

const hexColorSchema = z
  .string()
  .regex(
    /^#[0-9a-fA-F]{6}$/,
    "Mã màu không hợp lệ"
  );

// ======================================
// 6. POSTER DESIGN
// ======================================

export const posterLayoutSchema = z.enum([
  "auto",
  "full_background",
  "split",
  "curved",
  "editorial",
  "geometric",
  "minimal",
]);

export const posterImagePlacementSchema =
  z.enum([
    "auto",
    "background",
    "illustration",
    "none",
  ]);

export type PosterLayout =
  z.infer<typeof posterLayoutSchema>;

export type PosterImagePlacement =
  z.infer<typeof posterImagePlacementSchema>;



export const posterDesignSchema = z
  .object({
    ratio: posterRatioSchema,

    style: resolvedPosterStyleSchema,

    primaryColor: z
      .string()
      .regex(/^#[0-9a-fA-F]{6}$/)
      .optional(),

    accentColor: z
      .string()
      .regex(/^#[0-9a-fA-F]{6}$/)
      .optional(),

    layout: posterLayoutSchema
      .default("auto"),

    imagePlacement:
      posterImagePlacementSchema
        .default("auto"),

    useImageColors: z
      .boolean()
      .default(true),
  })
  .strict();


// ======================================
// 7. RENDER POSTER REQUEST
// ======================================

export const renderPosterSchema = z
  .object({
    job: posterJobSchema,

    // Contact is only accepted in a render request, never from Gemini.
    content: posterContentSchema.extend({
      contactEmail: z
        .string()
        .trim()
        .email("Email nhận CV không hợp lệ")
        .max(120)
        .optional(),
    }),

    design: posterDesignSchema,
  })
  .strict();

// ======================================
// 8. TYPES
// ======================================

export type PosterLanguage =
  z.infer<typeof posterLanguageSchema>;

export type PosterStyle =
  z.infer<typeof posterStyleSchema>;

export type ResolvedPosterStyle =
  z.infer<typeof resolvedPosterStyleSchema>;

export type PosterRatio =
  z.infer<typeof posterRatioSchema>;

export type PosterJob =
  z.infer<typeof posterJobSchema>;

export type PosterContent =
  z.infer<typeof posterContentSchema>;

export type PosterDesign =
  z.infer<typeof posterDesignSchema>;

export type GeneratePosterInput =
  z.infer<typeof generatePosterSchema>;

export type RenderPosterInput =
  z.infer<typeof renderPosterSchema>;

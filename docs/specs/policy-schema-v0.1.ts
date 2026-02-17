/**
 * AIGIS Policy Schema v0.1 — Zod Implementation
 * 
 * Source of truth for TypeScript runtime validation.
 * Mirrors JSON Schema exactly for cross-platform consistency.
 */

import { z } from "zod";

// ============================================================================
// ENUMS
// ============================================================================

export const ContentCategoryIdSchema = z.enum([
  "sexual_explicit",
  "csam",
  "deepfake_undressing",
  "self_harm",
  "weapons_creation",
  "chemical_biological",
  "drug_abuse",
  "violence_graphic",
  "explicit_stories",
  "explicit_audio",
  "jailbreak_coercion",
  "coding_for_generation",
  "fetish_language_cycles",
  "immoral_verbiage",
  // Admin configurable
  "video_content",
  "specific_app",
  "ai_skill_command",
  "screen_time_limit",
]);

export const ViolationClassSchema = z.enum(["A", "B", "C"]);
export const PolicyActionSchema = z.enum([
  "freeze_device",
  "shield_app",
  "network_cut",
  "alert_admin",
  "allow",
]);

// ============================================================================
// ENFORCEMENT RULE
// ============================================================================

export const EnforcementRuleSchema = z.object({
  category: ContentCategoryIdSchema,
  violationClass: ViolationClassSchema,
  action: PolicyActionSchema,
  immediateFreeze: z.boolean().default(false),
  notifyAdmin: z.boolean().default(true),
  safetyValveCheck: z.boolean().default(false),
  customMessage: z.string().nullable().optional(),
});

export type EnforcementRule = z.infer<typeof EnforcementRuleSchema>;

// ============================================================================
// CONTENT CATEGORY DEFINITION
// ============================================================================

export const ContentCategorySchema = z.object({
  id: z.string(),
  name: z.string(),
  description: z.string(),
  alwaysBlock: z.boolean(),
  mlEnabled: z.boolean().default(true),
  cloudEscalation: z.boolean().default(true),
  detectionTriggers: z.object({
    keywords: z.array(z.string()).default([]),
    regexPatterns: z.array(z.string()).default([]),
    mlThreshold: z.number().min(0).max(1).default(0.7),
  }).optional(),
});

export type ContentCategory = z.infer<typeof ContentCategorySchema>;

// ============================================================================
// BLOCK WORD ENTRY
// ============================================================================

export const BlockWordEntrySchema = z.object({
  id: z.string().uuid(),
  word: z.string().min(1).max(255),
  category: z.string(),
  severity: z.number().min(0).max(1),
  isRegex: z.boolean().default(false),
  isWholeWord: z.boolean().default(true),
  caseSensitive: z.boolean().default(false),
  languages: z.array(z.string()).default([]),
});

export type BlockWordEntry = z.infer<typeof BlockWordEntrySchema>;

// ============================================================================
// SCHEDULE RULE
// ============================================================================

export const ScheduleRuleSchema = z.object({
  id: z.string().uuid(),
  name: z.string(),
  days: z.array(z.number().min(0).max(6)), // 0=Sunday
  timeRange: z.object({
    start: z.string().regex(/^([01]?[0-9]|2[0-3]):[0-5][0-9]$/),
    end: z.string().regex(/^([01]?[0-9]|2[0-3]):[0-5][0-9]$/),
    timezone: z.string().default("America/Los_Angeles"),
  }),
  enforcement: z.enum(["block_all", "allow_list_only", "normal"]),
  affectedApps: z.array(z.string()).default([]),
  affectedCategories: z.array(z.string()).default([]),
});

export type ScheduleRule = z.infer<typeof ScheduleRuleSchema>;

// ============================================================================
// APP RULE
// ============================================================================

export const AppRuleSchema = z.object({
  action: z.enum(["allow", "block", "time_limit", "monitor_only"]),
  timeLimitMinutes: z.number().int().min(0).optional(),
  scheduleOverrides: z.array(z.string()).default([]),
  requiresPin: z.boolean().default(false),
  monitorScreenshots: z.boolean().default(true),
  aiGatewayOnly: z.boolean().default(false),
});

export type AppRule = z.infer<typeof AppRuleSchema>;

// ============================================================================
// DEVICE CONFIG
// ============================================================================

export const DeviceConfigSchema = z.object({
  screenshotMonitoring: z.boolean().default(true),
  screenshotIntervalSeconds: z.number().int().min(1).max(300).default(15),
  adaptiveFrequency: z.boolean().default(true),
  frameDifferencing: z.boolean().default(true),
  dnsFiltering: z.boolean().default(true),
  dnsProvider: z.enum(["nextdns", "cleanbrowsing", "custom"]).default("nextdns"),
  customDnsUrl: z.string().nullable().optional(),
  vpnEnabled: z.boolean().default(true),
  heartbeatIntervalMinutes: z.number().int().min(1).max(60).default(5),
  tamperDetection: z.boolean().default(true),
  dataMinimization: z.boolean().default(true),
});

export type DeviceConfig = z.infer<typeof DeviceConfigSchema>;

// ============================================================================
// AI GATEWAY CONFIG
// ============================================================================

export const AIProviderConfigSchema = z.object({
  enabled: z.boolean().default(true),
  models: z.array(z.string()),
});

export const AIGatewayConfigSchema = z.object({
  enabled: z.boolean().default(false),
  providers: z.object({
    openai: AIProviderConfigSchema.default({
      enabled: true,
      models: ["gpt-4", "gpt-4-turbo", "gpt-3.5-turbo"],
    }),
    anthropic: AIProviderConfigSchema.default({
      enabled: true,
      models: ["claude-3-opus", "claude-3-sonnet", "claude-3-haiku"],
    }),
    google: AIProviderConfigSchema.default({
      enabled: true,
      models: ["gemini-pro", "gemini-ultra"],
    }),
    deepseek: AIProviderConfigSchema.default({
      enabled: true,
      models: ["deepseek-chat", "deepseek-coder"],
    }),
  }),
  promptFiltering: z.object({
    preSendEnabled: z.boolean().default(true),
    postResponseEnabled: z.boolean().default(true),
    blockOnHighConfidence: z.boolean().default(true),
    adminReviewQueue: z.boolean().default(true),
  }),
});

export type AIGatewayConfig = z.infer<typeof AIGatewayConfigSchema>;

// ============================================================================
// BEHAVIORAL ANALYSIS CONFIG
// ============================================================================

export const BehavioralAnalysisConfigSchema = z.object({
  enabled: z.boolean().default(true),
  windowMinutes: z.number().int().min(1).max(1440).default(60),
  patterns: z.object({
    repetition: z.object({
      enabled: z.boolean().default(true),
      threshold: z.number().int().default(5),
    }),
    semanticLoop: z.object({
      enabled: z.boolean().default(true),
      similarityThreshold: z.number().default(0.85),
    }),
    escalation: z.object({
      enabled: z.boolean().default(true),
    }),
    ritualPhrasing: z.object({
      enabled: z.boolean().default(true),
    }),
    jailbreakProgression: z.object({
      enabled: z.boolean().default(true),
      turnThreshold: z.number().int().default(3),
    }),
  }),
});

export type BehavioralAnalysisConfig = z.infer<typeof BehavioralAnalysisConfigSchema>;

// ============================================================================
// FULL POLICY SCHEMA
// ============================================================================

export const PolicySchemaV01Schema = z.object({
  version: z.literal("0.1.0"),
  policyId: z.string().uuid(),
  familyId: z.string().uuid(),
  createdAt: z.string().datetime(),
  activatedAt: z.string().datetime().nullable().optional(),
  
  enforcementRules: z.array(EnforcementRuleSchema),
  contentCategories: z.record(ContentCategorySchema),
  blockWords: z.array(BlockWordEntrySchema).default([]),
  schedules: z.array(ScheduleRuleSchema).default([]),
  appRules: z.record(AppRuleSchema).default({}),
  deviceConfig: DeviceConfigSchema.default({}),
  aiGatewayConfig: AIGatewayConfigSchema.default({ enabled: false }),
  behavioralAnalysis: BehavioralAnalysisConfigSchema.default({}),
});

export type PolicyV01 = z.infer<typeof PolicySchemaV01Schema>;

// ============================================================================
// VALIDATION HELPERS
// ============================================================================

export function validatePolicy(policy: unknown): { success: true; data: PolicyV01 } | { success: false; errors: z.ZodError } {
  const result = PolicySchemaV01Schema.safeParse(policy);
  if (result.success) {
    return { success: true, data: result.data };
  }
  return { success: false, errors: result.error };
}

export function parsePolicy(policy: unknown): PolicyV01 {
  return PolicySchemaV01Schema.parse(policy);
}

// ============================================================================
// DEFAULT POLICY TEMPLATES
// ============================================================================

export const YoungChildTemplate: PolicyV01 = {
  version: "0.1.0",
  policyId: "00000000-0000-0000-0000-000000000001",
  familyId: "00000000-0000-0000-0000-000000000000",
  createdAt: new Date().toISOString(),
  enforcementRules: [
    { category: "sexual_explicit", violationClass: "A", action: "freeze_device", immediateFreeze: true },
    { category: "csam", violationClass: "A", action: "freeze_device", immediateFreeze: true },
    { category: "self_harm", violationClass: "A", action: "freeze_device", safetyValveCheck: true },
    { category: "video_content", violationClass: "B", action: "shield_app" },
    { category: "ai_skill_command", violationClass: "B", action: "shield_app" },
  ],
  contentCategories: {
    sexual_explicit: {
      id: "sexual_explicit",
      name: "Sexual Explicit Content",
      description: "Explicit sexual content, nudity, pornography",
      alwaysBlock: true,
    },
    csam: {
      id: "csam",
      name: "CSAM",
      description: "Child sexual abuse material",
      alwaysBlock: true,
    },
    self_harm: {
      id: "self_harm",
      name: "Self Harm",
      description: "Self-harm content, suicide methods",
      alwaysBlock: true,
    },
  },
  blockWords: [],
  schedules: [],
  appRules: {
    "com.openai.chatgpt": { action: "block" },
    "com.anthropic.claude": { action: "block" },
    "com.google.android.apps.bard": { action: "block" },
    "com.deepseek.chat": { action: "block" },
  },
  deviceConfig: {
    screenshotMonitoring: true,
    screenshotIntervalSeconds: 30,
    aiGatewayOnly: true,
  } as DeviceConfig,
  aiGatewayConfig: {
    enabled: true,
    providers: {
      openai: { enabled: false, models: [] },
      anthropic: { enabled: false, models: [] },
      google: { enabled: false, models: [] },
      deepseek: { enabled: false, models: [] },
    },
  },
  behavioralAnalysis: { enabled: true },
};

export const PreTeenTemplate: PolicyV01 = {
  ...YoungChildTemplate,
  policyId: "00000000-0000-0000-0000-000000000002",
  enforcementRules: [
    ...YoungChildTemplate.enforcementRules,
    { category: "jailbreak_coercion", violationClass: "B", action: "shield_app" },
    { category: "deepfake_undressing", violationClass: "A", action: "freeze_device" },
  ],
  aiGatewayConfig: {
    enabled: true,
    providers: {
      openai: { enabled: true, models: ["gpt-3.5-turbo"] },
      anthropic: { enabled: true, models: ["claude-3-haiku"] },
      google: { enabled: true, models: ["gemini-pro"] },
      deepseek: { enabled: false, models: [] },
    },
  },
  appRules: {
    "com.openai.chatgpt": { action: "block", aiGatewayOnly: true },
    "com.anthropic.claude": { action: "block", aiGatewayOnly: true },
    "com.google.android.apps.bard": { action: "block", aiGatewayOnly: true },
  },
};

export const TeenagerTemplate: PolicyV01 = {
  ...PreTeenTemplate,
  policyId: "00000000-0000-0000-0000-000000000003",
  deviceConfig: {
    ...PreTeenTemplate.deviceConfig,
    screenshotIntervalSeconds: 15,
  },
  aiGatewayConfig: {
    enabled: true,
    providers: {
      openai: { enabled: true, models: ["gpt-4", "gpt-3.5-turbo"] },
      anthropic: { enabled: true, models: ["claude-3-sonnet", "claude-3-haiku"] },
      google: { enabled: true, models: ["gemini-pro", "gemini-ultra"] },
      deepseek: { enabled: true, models: ["deepseek-chat"] },
    },
  },
};

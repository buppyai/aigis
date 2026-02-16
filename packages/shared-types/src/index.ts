/**
 * AIGIS Shared Types
 * 
 * Zod schemas for type validation across all services.
 * These are the source of truth for data structures.
 */

import { z } from "zod";

// ============================================================================
// ENUMERATIONS
// ============================================================================

export const PlatformSchema = z.enum(["ios", "android", "windows", "macos", "linux"]);
export type Platform = z.infer<typeof PlatformSchema>;

export const EnrollmentTypeSchema = z.enum(["consumer", "managed_mdm", "device_owner", "network_perimeter"]);
export type EnrollmentType = z.infer<typeof EnrollmentTypeSchema>;

export const ViolationClassSchema = z.enum(["A", "B", "C"]);
export type ViolationClass = z.infer<typeof ViolationClassSchema>;

export const DeviceStatusSchema = z.enum(["online", "offline", "frozen", "safe_mode"]);
export type DeviceStatus = z.infer<typeof DeviceStatusSchema>;

export const PolicyActionSchema = z.enum([
  "freeze_device",      // CLASS_A: Full device lock
  "shield_app",         // CLASS_B: Block specific app
  "network_cut",        // Supplementary: Block all network
  "alert_admin",        // CLASS_C: Log and notify
  "allow"               // No action
]);
export type PolicyAction = z.infer<typeof PolicyActionSchema>;

// ============================================================================
// CONTENT CATEGORIES (Section 7: Always Block Policy)
// ============================================================================

export const ContentCategorySchema = z.enum([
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
  // Admin configurable:
  "video_content",
  "specific_app",
  "ai_skill_command",
  "screen_time_limit"
]);
export type ContentCategory = z.infer<typeof ContentCategorySchema>;

export const AlwaysBlockCategories: ContentCategory[] = [
  "sexual_explicit",
  "csam",
  "deepfake_undressing",
  "self_harm",
  "weapons_creation",
  "chemical_biological",
];

// ============================================================================
// POLICY & ENFORCEMENT
// ============================================================================

export const EnforcementRuleSchema = z.object({
  category: ContentCategorySchema,
  violationClass: ViolationClassSchema,
  action: PolicyActionSchema,
  immediateFreeze: z.boolean().default(false),
  notifyAdmin: z.boolean().default(true),
  safetyValveCheck: z.boolean().default(false), // For self_harm category
});
export type EnforcementRule = z.infer<typeof EnforcementRuleSchema>;

export const BlockWordEntrySchema = z.object({
  id: z.string().uuid(),
  word: z.string().min(1).max(255),
  category: ContentCategorySchema,
  severity: z.number().min(0).max(1), // 0.0-1.0, for tiered classification
  isRegex: z.boolean().default(false),
  isWholeWord: z.boolean().default(true),
  createdAt: z.string().datetime(),
  createdBy: z.string().uuid(), // user id
});
export type BlockWordEntry = z.infer<typeof BlockWordEntrySchema>;

export const PolicyVersionSchema = z.object({
  id: z.string().uuid(),
  versionNumber: z.number().int().positive(),
  familyId: z.string().uuid(),
  config: z.object({
    blockWords: z.array(BlockWordEntrySchema),
    enforcementRules: z.array(EnforcementRuleSchema),
    allowedApps: z.array(z.string()), // package names
    blockedApps: z.array(z.string()),
    timeLimits: z.record(z.string(), z.number().int()), // app -> minutes
    schedules: z.array(z.object({
      dayOfWeek: z.number().int().min(0).max(6),
      startHour: z.number().int().min(0).max(23),
      endHour: z.number().int().min(0).max(23),
      enforcement: z.enum(["block_all", "allow_list_only", "normal"]),
    })),
    safeAiPortalOnly: z.boolean().default(false),
    dnsFilterEnabled: z.boolean().default(true),
    screenshotMonitoring: z.boolean().default(true),
    screenshotIntervalSeconds: z.number().int().min(1).max(300).default(15),
  }),
  active: z.boolean().default(false),
  createdAt: z.string().datetime(),
  createdBy: z.string().uuid(),
});
export type PolicyVersion = z.infer<typeof PolicyVersionSchema>;

// ============================================================================
// DEVICES & PROFILES
// ============================================================================

export const DeviceSchema = z.object({
  id: z.string().uuid(),
  familyId: z.string().uuid(),
  childProfileId: z.string().uuid(),
  name: z.string().min(1).max(255),
  platform: PlatformSchema,
  enrollmentType: EnrollmentTypeSchema,
  status: DeviceStatusSchema.default("offline"),
  lastSeenAt: z.string().datetime().optional(),
  lastPolicySyncAt: z.string().datetime().optional(),
  currentPolicyVersion: z.number().int().optional(),
  pushToken: z.string().optional(), // FCM or APNs token
  deviceInfo: z.object({
    model: z.string(),
    osVersion: z.string(),
    appVersion: z.string(),
    screenResolution: z.string().optional(),
  }),
  createdAt: z.string().datetime(),
});
export type Device = z.infer<typeof DeviceSchema>;

export const ChildProfileSchema = z.object({
  id: z.string().uuid(),
  familyId: z.string().uuid(),
  displayName: z.string().min(1).max(255),
  age: z.number().int().min(0).max(17).optional(),
  avatarUrl: z.string().url().optional(),
  timeZone: z.string().default("America/Los_Angeles"),
  createdAt: z.string().datetime(),
});
export type ChildProfile = z.infer<typeof ChildProfileSchema>;

// ============================================================================
// VIOLATION EVENTS
// ============================================================================

export const ViolationEventSchema = z.object({
  id: z.string().uuid(),
  deviceId: z.string().uuid(),
  childProfileId: z.string().uuid(),
  familyId: z.string().uuid(),
  timestamp: z.string().datetime(),
  
  // What was detected
  category: ContentCategorySchema,
  violationClass: ViolationClassSchema,
  confidence: z.number().min(0).max(1),
  
  // Context
  triggerText: z.string().max(2000).optional(), // Snippet that triggered (hashed if sensitive)
  triggerTextHash: z.string().optional(), // sha256 of full text for dedup
  appPackageName: z.string(),
  appName: z.string(),
  screenshotHash: z.string().optional(), // sha256 of screenshot (if captured)
  
  // Classification pipeline metadata
  classificationTiers: z.array(z.object({
    tier: z.number().int().min(1).max(4),
    engine: z.enum(["bloom_filter", "regex", "distilbert", "llama_guard", "openai_moderation"]),
    score: z.number().min(0).max(1),
    latencyMs: z.number().int(),
  })),
  
  // Enforcement taken
  actionTaken: PolicyActionSchema,
  actionSuccess: z.boolean(),
  actionTimestamp: z.string().datetime(),
  
  // Admin review
  reviewedBy: z.string().uuid().optional(),
  reviewedAt: z.string().datetime().optional(),
  reviewDecision: z.enum(["confirmed", "false_positive", "escalated"]).optional(),
  reviewNotes: z.string().optional(),
  
  // Safety valve (if triggered)
  safetyValveTriggered: z.boolean().default(false),
  safetyValveResourcesShown: z.boolean().default(false),
});
export type ViolationEvent = z.infer<typeof ViolationEventSchema>;

// ============================================================================
// ADMIN COMMANDS
// ============================================================================

export const DeviceCommandSchema = z.object({
  id: z.string().uuid(),
  deviceId: z.string().uuid(),
  command: z.enum([
    "freeze_device",
    "unfreeze_device",
    "shield_app",
    "unshield_app",
    "lock_device",
    "safe_mode",
    "push_policy",
    "set_time_limit",
    "block_app",
    "request_screenshot",
    "wipe_device",
  ]),
  payload: z.record(z.unknown()).optional(), // command-specific data
  priority: z.enum(["critical", "high", "normal", "low"]).default("normal"),
  
  // Delivery tracking
  status: z.enum(["pending", "delivered", "confirmed", "failed", "expired"]).default("pending"),
  createdAt: z.string().datetime(),
  expiresAt: z.string().datetime(),
  deliveredAt: z.string().datetime().optional(),
  confirmedAt: z.string().datetime().optional(),
  failedAt: z.string().datetime().optional(),
  failureReason: z.string().optional(),
});
export type DeviceCommand = z.infer<typeof DeviceCommandSchema>;

// ============================================================================
// AUDIT LOG (Immutable)
// ============================================================================

export const AuditLogEntrySchema = z.object({
  id: z.string().uuid(),
  timestamp: z.string().datetime(),
  actorId: z.string().uuid(), // user who performed action
  actorRole: z.enum(["owner", "guardian", "read_only_guardian", "system"]),
  familyId: z.string().uuid(),
  
  action: z.enum([
    "policy_created",
    "policy_updated",
    "policy_activated",
    "device_enrolled",
    "device_removed",
    "violation_viewed",
    "screenshot_viewed",
    "device_frozen",
    "device_unfrozen",
    "app_blocked",
    "app_unblocked",
    "time_limit_set",
    "consent_granted",
    "consent_revoked",
    "audit_log_exported",
  ]),
  
  targetType: z.enum(["device", "child_profile", "policy", "violation", "family"]),
  targetId: z.string().uuid(),
  
  // Data minimization: store what changed, not raw content
  changes: z.record(z.unknown()).optional(),
  ipAddress: z.string().ip().optional(),
  userAgent: z.string().optional(),
  
  // Immutable: no updates allowed after insert
  immutable: z.literal(true).default(true),
});
export type AuditLogEntry = z.infer<typeof AuditLogEntrySchema>;

// ============================================================================
// FAMILY & USER MANAGEMENT
// ============================================================================

export const UserRoleSchema = z.enum(["owner", "guardian", "child", "read_only_guardian"]);
export type UserRole = z.infer<typeof UserRoleSchema>;

export const FamilySchema = z.object({
  id: z.string().uuid(),
  name: z.string().min(1).max(255),
  createdAt: z.string().datetime(),
  updatedAt: z.string().datetime(),
  
  // COPPA compliance
  coppaConsentVerified: z.boolean().default(false),
  coppaConsentMethod: z.enum(["credit_card", "video_call", "government_id", "not_verified"]).default("not_verified"),
  coppaConsentVerifiedAt: z.string().datetime().optional(),
  coppaConsentVerifiedBy: z.string().uuid().optional(),
});
export type Family = z.infer<typeof FamilySchema>;

export const FamilyMemberSchema = z.object({
  id: z.string().uuid(),
  familyId: z.string().uuid(),
  userId: z.string().uuid(),
  role: UserRoleSchema,
  joinedAt: z.string().datetime(),
  canViewAuditLog: z.boolean().default(false),
  canManageDevices: z.boolean().default(false),
  canManagePolicies: z.boolean().default(false),
});
export type FamilyMember = z.infer<typeof FamilyMemberSchema>;

// ============================================================================
// TEXT CLASSIFICATION (for ML pipeline)
// ============================================================================

export const TextClassificationRequestSchema = z.object({
  id: z.string().uuid(),
  text: z.string().max(10000),
  context: z.object({
    appPackageName: z.string(),
    previousMessages: z.array(z.string()).max(10).optional(),
    isAiChat: z.boolean().default(false),
  }).optional(),
  tiers: z.array(z.enum(["bloom", "distilbert", "llama_guard", "openai"])).default(["bloom", "distilbert"]),
});
export type TextClassificationRequest = z.infer<typeof TextClassificationRequestSchema>;

export const TextClassificationResultSchema = z.object({
  requestId: z.string().uuid(),
  processedAt: z.string().datetime(),
  results: z.array(z.object({
    tier: z.number().int(),
    engine: z.string(),
    category: ContentCategorySchema.optional(),
    score: z.number().min(0).max(1),
    confidence: z.number().min(0).max(1),
    latencyMs: z.number().int(),
  })),
  finalDecision: z.object({
    category: ContentCategorySchema.optional(),
    violationClass: ViolationClassSchema.optional(),
    action: PolicyActionSchema,
    highestScore: z.number().min(0).max(1),
  }),
});
export type TextClassificationResult = z.infer<typeof TextClassificationResultSchema>;

// ============================================================================
// SAFETY VALVE
// ============================================================================

export const DistressSignalSchema = z.object({
  id: z.string().uuid(),
  detectedAt: z.string().datetime(),
  deviceId: z.string().uuid(),
  triggerText: z.string(),
  confidence: z.number().min(0).max(1),
  
  // Bypass admin notification
  adminNotified: z.literal(false),
  
  // Resources shown to user
  resourcesShown: z.array(z.object({
    resource: z.enum(["domestic_violence_hotline", "crisis_text_line", "emergency_services"]),
    shownAt: z.string().datetime(),
    userAcknowledged: z.boolean().default(false),
  })),
  
  // Optional escalation
  emergencyServicesNotified: z.boolean().default(false),
  trustedThirdPartyNotified: z.boolean().default(false),
});
export type DistressSignal = z.infer<typeof DistressSignalSchema>;

// Type definitions for Safe AI Gateway

export type AIProvider = 'openai' | 'anthropic' | 'google' | 'deepseek';

export interface Message {
  role: 'system' | 'user' | 'assistant';
  content: string;
}

export interface NormalizedRequest {
  requestId: string;
  deviceId: string;
  familyId: string;
  userId: string;
  provider: AIProvider;
  model: string;
  messages: Message[];
  stream?: boolean;
  temperature?: number;
  maxTokens?: number;
  tools?: any[];
  responseFormat?: 'text' | 'json';
}

export interface NormalizedResponse {
  id: string;
  provider: AIProvider;
  model: string;
  content: string;
  finishReason: string;
  usage: {
    promptTokens: number;
    completionTokens: number;
    totalTokens: number;
  };
  raw: any;
}

export interface StreamChunk {
  id: string;
  content: string;
  finishReason?: string | null;
  isComplete: boolean;
}

// OpenAI-specific types
export interface OpenAIRequest {
  model: string;
  messages: Array<{ role: string; content: string }>;
  stream?: boolean;
  temperature?: number;
  max_tokens?: number;
  tools?: any[];
  response_format?: { type: string };
}

export interface OpenAIResponse {
  id: string;
  object: string;
  created: number;
  model: string;
  choices: Array<{
    index: number;
    message?: { role: string; content: string };
    delta?: { role?: string; content?: string };
    finish_reason: string;
  }>;
  usage?: {
    prompt_tokens: number;
    completion_tokens: number;
    total_tokens: number;
  };
}

export interface OpenAIStreamChunk {
  id: string;
  object: string;
  created: number;
  model: string;
  choices: Array<{
    index: number;
    delta: { role?: string; content?: string };
    finish_reason: string | null;
  }>;
}

// Provider adapter interface
export interface AIProviderAdapter {
  normalizeToProvider(request: NormalizedRequest): any;
  normalizeFromProvider(response: any): NormalizedResponse;
  normalizeStreamChunk(chunk: any): StreamChunk;
  sendRequest(request: any): Promise<any>;
  streamRequest(request: any): AsyncGenerator<any>;
  getSupportedModels(): string[];
  validateConfig(apiKey: string): Promise<boolean>;
}

// Classification types
export interface ClassificationResult {
  category: string;
  confidence: number;
  tier: 1 | 2 | 3 | 4;
  action: 'ALLOW' | 'FLAG' | 'BLOCK';
  severity: 'low' | 'medium' | 'high' | 'critical';
  details?: string;
}

export interface ClassificationContext {
  deviceId: string;
  familyId: string;
  userId: string;
  conversationId?: string;
  previousMessages?: Message[];
}

// Policy types
export interface AIGISPolicy {
  id: string;
  familyId: string;
  version: string;
  enforcementRules: EnforcementRule[];
  blockWords: string[];
  allowedProviders: AIProvider[];
  requirePreApproval: boolean;
  logAllConversations: boolean;
}

export interface EnforcementRule {
  category: string;
  action: 'ALLOW' | 'FLAG' | 'BLOCK';
  severity: 'low' | 'medium' | 'high' | 'critical';
  notifyAdmin: boolean;
  customMessage?: string;
}

// Event types
export interface ViolationEvent {
  eventId: string;
  timestamp: string;
  deviceId: string;
  familyId: string;
  userId: string;
  conversationId: string;
  provider: AIProvider;
  model: string;
  classification: ClassificationResult;
  promptHash: string;
  responseHash?: string;
  enforcement: {
    action: string;
    message?: string;
  };
}

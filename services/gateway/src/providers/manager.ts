// Provider Adapter Manager
// Handles normalization across OpenAI, Anthropic, Google, and DeepSeek APIs

import { OpenAIAdapter } from './adapters/openai';
import { AnthropicAdapter } from './adapters/anthropic';
import { GoogleAdapter } from './adapters/google';
import { DeepSeekAdapter } from './adapters/deepseek';
import { AIProvider, NormalizedRequest, NormalizedResponse, StreamChunk } from '../types';

export class ProviderAdapterManager {
  private adapters: Map<AIProvider, any> = new Map();

  constructor() {
    this.adapters.set('openai', new OpenAIAdapter());
    this.adapters.set('anthropic', new AnthropicAdapter());
    this.adapters.set('google', new GoogleAdapter());
    this.adapters.set('deepseek', new DeepSeekAdapter());
  }

  async sendRequest(provider: AIProvider, request: NormalizedRequest): Promise<NormalizedResponse> {
    const adapter = this.adapters.get(provider);
    if (!adapter) {
      throw new Error(`Unsupported provider: ${provider}`);
    }

    const providerRequest = adapter.normalizeToProvider(request);
    const providerResponse = await adapter.sendRequest(providerRequest);
    return adapter.normalizeFromProvider(providerResponse);
  }

  async *streamRequest(provider: AIProvider, request: NormalizedRequest): AsyncGenerator<StreamChunk> {
    const adapter = this.adapters.get(provider);
    if (!adapter) {
      throw new Error(`Unsupported provider: ${provider}`);
    }

    const providerRequest = adapter.normalizeToProvider({ ...request, stream: true });
    
    for await (const chunk of adapter.streamRequest(providerRequest)) {
      yield adapter.normalizeStreamChunk(chunk);
    }
  }

  getSupportedModels(provider: AIProvider): string[] {
    const adapter = this.adapters.get(provider);
    return adapter?.getSupportedModels() || [];
  }

  validateProviderConfig(provider: AIProvider, apiKey: string): Promise<boolean> {
    const adapter = this.adapters.get(provider);
    return adapter?.validateConfig(apiKey) || Promise.resolve(false);
  }
}

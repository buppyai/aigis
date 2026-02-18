// DeepSeek Provider Adapter
// Converts between AIGIS normalized format and DeepSeek API format
// DeepSeek uses OpenAI-compatible format

import axios from 'axios';
import { AIProviderAdapter, NormalizedRequest, NormalizedResponse, StreamChunk } from '../types';

interface DeepSeekRequest {
  model: string;
  messages: Array<{ role: string; content: string }>;
  stream?: boolean;
  temperature?: number;
  max_tokens?: number;
  top_p?: number;
  frequency_penalty?: number;
  presence_penalty?: number;
}

interface DeepSeekResponse {
  id: string;
  object: string;
  created: number;
  model: string;
  choices: Array<{
    index: number;
    message: { role: string; content: string };
    finish_reason: string;
  }>;
  usage: {
    prompt_tokens: number;
    completion_tokens: number;
    total_tokens: number;
  };
}

interface DeepSeekStreamChunk {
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

export class DeepSeekAdapter implements AIProviderAdapter {
  private baseURL = 'https://api.deepseek.com/v1';
  private apiKey: string;

  constructor() {
    this.apiKey = process.env.DEEPSEEK_API_KEY || '';
  }

  normalizeToProvider(request: NormalizedRequest): DeepSeekRequest {
    return {
      model: request.model || 'deepseek-chat',
      messages: request.messages.map(m => ({
        role: m.role,
        content: m.content
      })),
      stream: request.stream || false,
      temperature: request.temperature ?? 0.7,
      max_tokens: request.maxTokens,
      top_p: 1.0,
      frequency_penalty: 0,
      presence_penalty: 0
    };
  }

  normalizeFromProvider(response: DeepSeekResponse): NormalizedResponse {
    const choice = response.choices[0];
    return {
      id: response.id,
      provider: 'deepseek',
      model: response.model,
      content: choice.message?.content || '',
      finishReason: choice.finish_reason,
      usage: {
        promptTokens: response.usage.prompt_tokens,
        completionTokens: response.usage.completion_tokens,
        totalTokens: response.usage.total_tokens
      },
      raw: response
    };
  }

  normalizeStreamChunk(chunk: DeepSeekStreamChunk): StreamChunk {
    const delta = chunk.choices[0]?.delta;
    return {
      id: chunk.id,
      content: delta?.content || '',
      finishReason: chunk.choices[0]?.finish_reason,
      isComplete: !!chunk.choices[0]?.finish_reason
    };
  }

  async sendRequest(request: DeepSeekRequest): Promise<DeepSeekResponse> {
    const response = await axios.post(
      `${this.baseURL}/chat/completions`,
      request,
      {
        headers: {
          'Authorization': `Bearer ${this.apiKey}`,
          'Content-Type': 'application/json'
        },
        timeout: 60000
      }
    );
    return response.data;
  }

  async *streamRequest(request: DeepSeekRequest): AsyncGenerator<DeepSeekStreamChunk> {
    const response = await axios.post(
      `${this.baseURL}/chat/completions`,
      request,
      {
        headers: {
          'Authorization': `Bearer ${this.apiKey}`,
          'Content-Type': 'application/json'
        },
        responseType: 'stream',
        timeout: 120000
      }
    );

    const stream = response.data;
    let buffer = '';

    for await (const chunk of stream) {
      buffer += chunk.toString();
      const lines = buffer.split('\n');
      buffer = lines.pop() || '';

      for (const line of lines) {
        if (line.startsWith('data: ')) {
          const data = line.slice(6);
          if (data === '[DONE]') return;
          
          try {
            const parsed: DeepSeekStreamChunk = JSON.parse(data);
            yield parsed;
          } catch (e) {
            // Skip malformed chunks
          }
        }
      }
    }
  }

  getSupportedModels(): string[] {
    return [
      'deepseek-chat',
      'deepseek-coder',
      'deepseek-reasoner'
    ];
  }

  async validateConfig(apiKey: string): Promise<boolean> {
    try {
      await axios.get(`${this.baseURL}/models`, {
        headers: { 'Authorization': `Bearer ${apiKey}` },
        timeout: 10000
      });
      return true;
    } catch {
      return false;
    }
  }
}

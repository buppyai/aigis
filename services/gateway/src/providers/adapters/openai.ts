// OpenAI Provider Adapter
// Converts between AIGIS normalized format and OpenAI API format

import axios, { AxiosResponse } from 'axios';
import { 
  AIProviderAdapter, 
  NormalizedRequest, 
  NormalizedResponse, 
  StreamChunk,
  OpenAIRequest,
  OpenAIResponse,
  OpenAIStreamChunk
} from '../types';

export class OpenAIAdapter implements AIProviderAdapter {
  private baseURL = 'https://api.openai.com/v1';
  private apiKey: string;

  constructor() {
    this.apiKey = process.env.OPENAI_API_KEY || '';
  }

  normalizeToProvider(request: NormalizedRequest): OpenAIRequest {
    return {
      model: request.model || 'gpt-4',
      messages: request.messages.map(m => ({
        role: m.role as 'system' | 'user' | 'assistant',
        content: m.content
      })),
      stream: request.stream || false,
      temperature: request.temperature ?? 0.7,
      max_tokens: request.maxTokens,
      tools: request.tools,
      response_format: request.responseFormat === 'json' ? { type: 'json_object' } : undefined
    };
  }

  normalizeFromProvider(response: OpenAIResponse): NormalizedResponse {
    const choice = response.choices[0];
    return {
      id: response.id,
      provider: 'openai',
      model: response.model,
      content: choice.message?.content || '',
      finishReason: choice.finish_reason,
      usage: {
        promptTokens: response.usage?.prompt_tokens || 0,
        completionTokens: response.usage?.completion_tokens || 0,
        totalTokens: response.usage?.total_tokens || 0
      },
      raw: response
    };
  }

  normalizeStreamChunk(chunk: OpenAIStreamChunk): StreamChunk {
    const delta = chunk.choices[0]?.delta;
    return {
      id: chunk.id,
      content: delta?.content || '',
      finishReason: chunk.choices[0]?.finish_reason,
      isComplete: !!chunk.choices[0]?.finish_reason
    };
  }

  async sendRequest(request: OpenAIRequest): Promise<OpenAIResponse> {
    const response: AxiosResponse<OpenAIResponse> = await axios.post(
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

  async *streamRequest(request: OpenAIRequest): AsyncGenerator<OpenAIStreamChunk> {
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
            const parsed: OpenAIStreamChunk = JSON.parse(data);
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
      'gpt-4o',
      'gpt-4o-mini',
      'gpt-4-turbo',
      'gpt-4',
      'gpt-3.5-turbo'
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

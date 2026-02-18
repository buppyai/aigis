// Anthropic Provider Adapter
// Converts between AIGIS normalized format and Anthropic Claude API format

import axios from 'axios';
import { AIProviderAdapter, NormalizedRequest, NormalizedResponse, StreamChunk } from '../types';

interface AnthropicRequest {
  model: string;
  max_tokens: number;
  messages: Array<{ role: string; content: string }>;
  system?: string;
  stream?: boolean;
  temperature?: number;
  tools?: any[];
}

interface AnthropicResponse {
  id: string;
  type: string;
  role: string;
  content: Array<{ type: string; text: string }>;
  model: string;
  stop_reason: string | null;
  usage: {
    input_tokens: number;
    output_tokens: number;
  };
}

interface AnthropicStreamChunk {
  type: string;
  delta?: { text?: string; stop_reason?: string };
  message?: { usage: { output_tokens: number } };
}

export class AnthropicAdapter implements AIProviderAdapter {
  private baseURL = 'https://api.anthropic.com/v1';
  private apiKey: string;

  constructor() {
    this.apiKey = process.env.ANTHROPIC_API_KEY || '';
  }

  normalizeToProvider(request: NormalizedRequest): AnthropicRequest {
    // Extract system message if present
    const systemMessage = request.messages.find(m => m.role === 'system');
    const nonSystemMessages = request.messages.filter(m => m.role !== 'system');

    return {
      model: request.model || 'claude-3-opus-20240229',
      max_tokens: request.maxTokens || 4096,
      messages: nonSystemMessages.map(m => ({
        role: m.role === 'assistant' ? 'assistant' : 'user',
        content: m.content
      })),
      system: systemMessage?.content,
      stream: request.stream || false,
      temperature: request.temperature ?? 0.7,
      tools: request.tools
    };
  }

  normalizeFromProvider(response: AnthropicResponse): NormalizedResponse {
    const textContent = response.content.find(c => c.type === 'text');
    return {
      id: response.id,
      provider: 'anthropic',
      model: response.model,
      content: textContent?.text || '',
      finishReason: response.stop_reason || 'stop',
      usage: {
        promptTokens: response.usage.input_tokens,
        completionTokens: response.usage.output_tokens,
        totalTokens: response.usage.input_tokens + response.usage.output_tokens
      },
      raw: response
    };
  }

  normalizeStreamChunk(chunk: AnthropicStreamChunk): StreamChunk {
    return {
      id: '', // Will be filled by parent
      content: chunk.delta?.text || '',
      finishReason: chunk.delta?.stop_reason,
      isComplete: chunk.type === 'message_stop'
    };
  }

  async sendRequest(request: AnthropicRequest): Promise<AnthropicResponse> {
    const response = await axios.post(
      `${this.baseURL}/messages`,
      request,
      {
        headers: {
          'x-api-key': this.apiKey,
          'Content-Type': 'application/json',
          'anthropic-version': '2023-06-01'
        },
        timeout: 60000
      }
    );
    return response.data;
  }

  async *streamRequest(request: AnthropicRequest): AsyncGenerator<AnthropicStreamChunk> {
    const response = await axios.post(
      `${this.baseURL}/messages`,
      request,
      {
        headers: {
          'x-api-key': this.apiKey,
          'Content-Type': 'application/json',
          'anthropic-version': '2023-06-01'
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
          
          try {
            const parsed: AnthropicStreamChunk = JSON.parse(data);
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
      'claude-3-opus-20240229',
      'claude-3-sonnet-20240229',
      'claude-3-haiku-20240307',
      'claude-3-5-sonnet-20240620'
    ];
  }

  async validateConfig(apiKey: string): Promise<boolean> {
    try {
      await axios.get(`${this.baseURL}/models`, {
        headers: { 
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01'
        },
        timeout: 10000
      });
      return true;
    } catch {
      return false;
    }
  }
}

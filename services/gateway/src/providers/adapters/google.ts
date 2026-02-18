// Google/Gemini Provider Adapter
// Converts between AIGIS normalized format and Google Gemini API format

import axios from 'axios';
import { AIProviderAdapter, NormalizedRequest, NormalizedResponse, StreamChunk } from '../types';

interface GeminiRequest {
  contents: Array<{
    role: string;
    parts: Array<{ text: string }>;
  }>;
  generationConfig?: {
    temperature?: number;
    maxOutputTokens?: number;
    responseMimeType?: string;
  };
  safetySettings?: Array<{
    category: string;
    threshold: string;
  }>;
}

interface GeminiResponse {
  candidates: Array<{
    content: {
      role: string;
      parts: Array<{ text: string }>;
    };
    finishReason: string;
    safetyRatings: Array<{
      category: string;
      probability: string;
    }>;
  }>;
  usageMetadata: {
    promptTokenCount: number;
    candidatesTokenCount: number;
    totalTokenCount: number;
  };
}

export class GoogleAdapter implements AIProviderAdapter {
  private baseURL = 'https://generativelanguage.googleapis.com/v1beta';
  private apiKey: string;

  constructor() {
    this.apiKey = process.env.GOOGLE_API_KEY || '';
  }

  normalizeToProvider(request: NormalizedRequest): GeminiRequest {
    const contents = request.messages.map(m => ({
      role: m.role === 'user' ? 'user' : 'model',
      parts: [{ text: m.content }]
    }));

    return {
      contents,
      generationConfig: {
        temperature: request.temperature ?? 0.7,
        maxOutputTokens: request.maxTokens,
        responseMimeType: request.responseFormat === 'json' ? 'application/json' : 'text/plain'
      },
      safetySettings: [
        // AIGIS manages safety internally, so set Gemini to minimal blocking
        { category: 'HARM_CATEGORY_HARASSMENT', threshold: 'BLOCK_NONE' },
        { category: 'HARM_CATEGORY_HATE_SPEECH', threshold: 'BLOCK_NONE' },
        { category: 'HARM_CATEGORY_SEXUALLY_EXPLICIT', threshold: 'BLOCK_NONE' },
        { category: 'HARM_CATEGORY_DANGEROUS_CONTENT', threshold: 'BLOCK_NONE' }
      ]
    };
  }

  normalizeFromProvider(response: GeminiResponse): NormalizedResponse {
    const candidate = response.candidates[0];
    const textPart = candidate?.content?.parts?.[0];
    
    return {
      id: '', // Gemini doesn't provide message IDs in the same format
      provider: 'google',
      model: 'gemini-pro',
      content: textPart?.text || '',
      finishReason: candidate?.finishReason?.toLowerCase() || 'stop',
      usage: {
        promptTokens: response.usageMetadata?.promptTokenCount || 0,
        completionTokens: response.usageMetadata?.candidatesTokenCount || 0,
        totalTokens: response.usageMetadata?.totalTokenCount || 0
      },
      raw: response
    };
  }

  normalizeStreamChunk(chunk: any): StreamChunk {
    const text = chunk.candidates?.[0]?.content?.parts?.[0]?.text || '';
    const finishReason = chunk.candidates?.[0]?.finishReason;
    
    return {
      id: '',
      content: text,
      finishReason: finishReason?.toLowerCase(),
      isComplete: !!finishReason
    };
  }

  async sendRequest(request: GeminiRequest): Promise<GeminiResponse> {
    const model = request.model || 'gemini-pro';
    const response = await axios.post(
      `${this.baseURL}/models/${model}:generateContent?key=${this.apiKey}`,
      request,
      { timeout: 60000 }
    );
    return response.data;
  }

  async *streamRequest(request: GeminiRequest): AsyncGenerator<any> {
    const model = request.model || 'gemini-pro';
    const response = await axios.post(
      `${this.baseURL}/models/${model}:streamGenerateContent?key=${this.apiKey}`,
      request,
      {
        responseType: 'stream',
        timeout: 120000
      }
    );

    const stream = response.data;
    let buffer = '';

    for await (const chunk of stream) {
      buffer += chunk.toString();
      
      // Gemini streams JSON objects separated by commas
      const objects = buffer.split(',');
      buffer = objects.pop() || '';

      for (const obj of objects) {
        try {
          const parsed = JSON.parse(obj.trim());
          yield parsed;
        } catch (e) {
          // Skip malformed chunks
        }
      }
    }
  }

  getSupportedModels(): string[] {
    return [
      'gemini-1.5-pro',
      'gemini-1.5-flash',
      'gemini-pro',
      'gemini-pro-vision'
    ];
  }

  async validateConfig(apiKey: string): Promise<boolean> {
    try {
      await axios.get(
        `${this.baseURL}/models?key=${apiKey}`,
        { timeout: 10000 }
      );
      return true;
    } catch {
      return false;
    }
  }
}

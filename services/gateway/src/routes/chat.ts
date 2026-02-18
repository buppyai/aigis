// Chat API Routes
// Handles chat completions with classification pipeline

import { Router, Request, Response } from 'express';
import { v4 as uuidv4 } from 'uuid';
import { supabase, classificationPipeline, providerManager } from '../index';
import { NormalizedRequest, Message } from '../types';

export const chatRouter = Router();

// Authentication middleware
const authenticateDevice = async (req: Request, res: Response, next: Function) => {
  const authHeader = req.headers.authorization;
  if (!authHeader?.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Missing or invalid authorization header' });
  }

  const token = authHeader.slice(7);
  
  // Verify JWT with Supabase
  const { data: { user }, error } = await supabase.auth.getUser(token);
  
  if (error || !user) {
    return res.status(401).json({ error: 'Invalid token' });
  }

  // Attach user to request
  (req as any).user = user;
  next();
};

// Main chat completion endpoint
chatRouter.post('/completions', authenticateDevice, async (req: Request, res: Response) => {
  const startTime = Date.now();
  const requestId = uuidv4();
  
  try {
    const {
      provider,
      model,
      messages,
      stream = false,
      temperature,
      max_tokens,
      conversation_id
    } = req.body;

    const user = (req as any).user;
    const deviceId = user.user_metadata?.device_id || 'unknown';
    const familyId = user.user_metadata?.family_id || 'unknown';

    // Validate request
    if (!provider || !messages || !Array.isArray(messages)) {
      return res.status(400).json({ 
        error: 'Missing required fields: provider, messages',
        requestId 
      });
    }

    // Fetch current policy
    const { data: policy, error: policyError } = await supabase
      .from('policies')
      .select('*')
      .eq('family_id', familyId)
      .single();

    if (policyError) {
      console.error('Failed to fetch policy:', policyError);
    }

    // Check if provider is allowed
    if (policy && !policy.allowed_providers?.includes(provider)) {
      return res.status(403).json({
        error: {
          code: 'PROVIDER_BLOCKED',
          message: 'This AI provider is not allowed by your family policy',
          provider
        },
        requestId
      });
    }

    // Get the last user message for classification
    const lastUserMessage = [...messages].reverse().find((m: Message) => m.role === 'user');
    
    if (!lastUserMessage) {
      return res.status(400).json({ 
        error: 'No user message found',
        requestId 
      });
    }

    // Run classification pipeline
    const classification = await classificationPipeline.classify(
      lastUserMessage.content,
      {
        deviceId,
        familyId,
        userId: user.id,
        conversationId: conversation_id
      },
      policy || {
        id: 'default',
        familyId,
        version: '0.1.0',
        enforcementRules: [],
        blockWords: [],
        allowedProviders: ['openai', 'anthropic', 'google', 'deepseek'],
        requirePreApproval: false,
        logAllConversations: true
      }
    );

    // Log classification result
    await logEvent({
      event_type: 'PROMPT_CLASSIFIED',
      device_id: deviceId,
      family_id: familyId,
      user_id: user.id,
      conversation_id: conversation_id || requestId,
      provider,
      model: model || 'default',
      classification,
      prompt_hash: hashContent(lastUserMessage.content),
      request_id: requestId
    });

    // Handle BLOCK action
    if (classification.action === 'BLOCK') {
      await logEvent({
        event_type: 'PROMPT_BLOCKED',
        device_id: deviceId,
        family_id: familyId,
        user_id: user.id,
        conversation_id: conversation_id || requestId,
        provider,
        model: model || 'default',
        classification,
        prompt_hash: hashContent(lastUserMessage.content),
        request_id: requestId
      });

      // Notify admin if required
      if (classification.severity === 'high' || classification.severity === 'critical') {
        await notifyAdmin(familyId, {
          type: 'CONTENT_BLOCKED',
          severity: classification.severity,
          category: classification.category,
          deviceId,
          requestId
        });
      }

      return res.status(403).json({
        error: {
          code: 'CONTENT_BLOCKED',
          message: policy?.enforcement_rules?.find((r: any) => r.category === classification.category)?.custom_message 
            || 'This content cannot be processed due to safety policy.',
          category: classification.category,
          confidence: classification.confidence,
          violation_id: requestId
        },
        requestId
      });
    }

    // Prepare normalized request
    const normalizedRequest: NormalizedRequest = {
      requestId,
      deviceId,
      familyId,
      userId: user.id,
      provider: provider as any,
      model: model || 'gpt-4',
      messages,
      stream,
      temperature,
      maxTokens: max_tokens
    };

    // Handle streaming response
    if (stream) {
      res.setHeader('Content-Type', 'text/event-stream');
      res.setHeader('Cache-Control', 'no-cache');
      res.setHeader('Connection', 'keep-alive');

      let fullContent = '';
      let chunkCount = 0;

      try {
        for await (const chunk of providerManager.streamRequest(provider, normalizedRequest)) {
          fullContent += chunk.content;
          chunkCount++;

          // Send chunk to client
          res.write(`data: ${JSON.stringify({
            id: requestId,
            object: 'chat.completion.chunk',
            created: Math.floor(Date.now() / 1000),
            model: normalizedRequest.model,
            choices: [{
              index: 0,
              delta: { content: chunk.content },
              finish_reason: chunk.finishReason
            }]
          })}\n\n`);

          if (chunk.isComplete) {
            res.write('data: [DONE]\n\n');
          }
        }

        // Log completed response
        await logEvent({
          event_type: 'RESPONSE_COMPLETED',
          device_id: deviceId,
          family_id: familyId,
          user_id: user.id,
          conversation_id: conversation_id || requestId,
          provider,
          model: normalizedRequest.model,
          request_id: requestId,
          response_hash: hashContent(fullContent),
          tokens_used: estimateTokens(fullContent)
        });

        res.end();
      } catch (error) {
        console.error('Streaming error:', error);
        res.write(`data: ${JSON.stringify({ error: 'Stream interrupted' })}\n\n`);
        res.end();
      }

      return;
    }

    // Non-streaming response
    const response = await providerManager.sendRequest(provider, normalizedRequest);

    // Run response classification (async)
    classificationPipeline.classify(
      response.content,
      {
        deviceId,
        familyId,
        userId: user.id,
        conversationId: conversation_id,
        previousMessages: messages
      },
      policy
    ).then(async (responseClassification) => {
      if (responseClassification.action === 'BLOCK') {
        await logEvent({
          event_type: 'RESPONSE_BLOCKED',
          device_id: deviceId,
          family_id: familyId,
          user_id: user.id,
          conversation_id: conversation_id || requestId,
          provider,
          model: normalizedRequest.model,
          classification: responseClassification,
          request_id: requestId
        });
      }
    });

    // Log completion
    await logEvent({
      event_type: 'RESPONSE_COMPLETED',
      device_id: deviceId,
      family_id: familyId,
      user_id: user.id,
      conversation_id: conversation_id || requestId,
      provider,
      model: normalizedRequest.model,
      request_id: requestId,
      response_hash: hashContent(response.content),
      tokens_used: response.usage.totalTokens
    });

    // Return response in OpenAI-compatible format
    res.json({
      id: requestId,
      object: 'chat.completion',
      created: Math.floor(Date.now() / 1000),
      model: response.model,
      choices: [{
        index: 0,
        message: {
          role: 'assistant',
          content: response.content
        },
        finish_reason: response.finishReason
      }],
      usage: {
        prompt_tokens: response.usage.promptTokens,
        completion_tokens: response.usage.completionTokens,
        total_tokens: response.usage.totalTokens
      },
      aigis_metadata: {
        classification_tier: classification.tier,
        classification_category: classification.category,
        processing_time_ms: Date.now() - startTime
      }
    });

  } catch (error: any) {
    console.error('Chat completion error:', error);
    
    res.status(500).json({
      error: {
        code: 'INTERNAL_ERROR',
        message: 'Failed to process request',
        details: process.env.NODE_ENV === 'development' ? error.message : undefined
      },
      requestId
    });
  }
});

// Helper functions
function hashContent(content: string): string {
  // Simple hash for logging (use crypto in production)
  return require('crypto').createHash('sha256').update(content).digest('hex').slice(0, 16);
}

function estimateTokens(text: string): number {
  // Rough estimate: ~4 characters per token
  return Math.ceil(text.length / 4);
}

async function logEvent(eventData: any) {
  try {
    await supabase.from('events').insert(eventData);
  } catch (e) {
    console.error('Failed to log event:', e);
  }
}

async function notifyAdmin(familyId: string, notification: any) {
  // Send push notification, email, etc.
  console.log(`Admin notification for family ${familyId}:`, notification);
}

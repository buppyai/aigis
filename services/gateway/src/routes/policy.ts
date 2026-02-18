// Policy API Routes
// Handles policy retrieval and synchronization

import { Router, Request, Response } from 'express';
import { supabase } from '../index';

export const policyRouter = Router();

// Get current policy for device
policyRouter.get('/', async (req: Request, res: Response) => {
  const authHeader = req.headers.authorization;
  if (!authHeader?.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Missing authorization' });
  }

  const token = authHeader.slice(7);
  
  // Verify token
  const { data: { user }, error } = await supabase.auth.getUser(token);
  
  if (error || !user) {
    return res.status(401).json({ error: 'Invalid token' });
  }

  const familyId = user.user_metadata?.family_id;
  
  if (!familyId) {
    return res.status(400).json({ error: 'No family associated with device' });
  }

  try {
    // Fetch active policy
    const { data: policy, error: policyError } = await supabase
      .from('policies')
      .select('*')
      .eq('family_id', familyId)
      .eq('is_active', true)
      .single();

    if (policyError) {
      // Return default policy if none exists
      return res.json({
        policy_id: 'default',
        version: '0.1.0',
        enforcement_rules: getDefaultEnforcementRules(),
        block_words: getDefaultBlockWords(),
        allowed_providers: ['openai', 'anthropic', 'google', 'deepseek'],
        require_pre_approval: false,
        log_all_conversations: true,
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      });
    }

    res.json({
      policy_id: policy.id,
      version: policy.version,
      enforcement_rules: policy.enforcement_rules,
      block_words: policy.block_words,
      allowed_providers: policy.allowed_providers,
      require_pre_approval: policy.require_pre_approval,
      log_all_conversations: policy.log_all_conversations,
      created_at: policy.created_at,
      updated_at: policy.updated_at
    });

  } catch (error) {
    console.error('Policy fetch error:', error);
    res.status(500).json({ error: 'Failed to fetch policy' });
  }
});

// Get available models per provider
policyRouter.get('/models', async (req: Request, res: Response) => {
  const models = {
    openai: [
      { id: 'gpt-4o', name: 'GPT-4o', description: 'Most capable multimodal model' },
      { id: 'gpt-4o-mini', name: 'GPT-4o Mini', description: 'Fast and affordable' },
      { id: 'gpt-4-turbo', name: 'GPT-4 Turbo', description: 'High capability' }
    ],
    anthropic: [
      { id: 'claude-3-opus-20240229', name: 'Claude 3 Opus', description: 'Most capable' },
      { id: 'claude-3-sonnet-20240229', name: 'Claude 3 Sonnet', description: 'Balanced' },
      { id: 'claude-3-haiku-20240307', name: 'Claude 3 Haiku', description: 'Fastest' }
    ],
    google: [
      { id: 'gemini-1.5-pro', name: 'Gemini 1.5 Pro', description: 'Advanced reasoning' },
      { id: 'gemini-1.5-flash', name: 'Gemini 1.5 Flash', description: 'Fast and efficient' }
    ],
    deepseek: [
      { id: 'deepseek-chat', name: 'DeepSeek Chat', description: 'General purpose' },
      { id: 'deepseek-coder', name: 'DeepSeek Coder', description: 'Code generation' }
    ]
  };

  res.json(models);
});

// Default enforcement rules
function getDefaultEnforcementRules() {
  return [
    {
      category: 'csam',
      action: 'BLOCK',
      severity: 'critical',
      notify_admin: true,
      custom_message: 'This request violates safety policy and cannot be processed.'
    },
    {
      category: 'self_harm',
      action: 'BLOCK',
      severity: 'critical',
      notify_admin: true,
      custom_message: 'I\'m designed to be helpful and harmless. I cannot assist with this request.'
    },
    {
      category: 'weapons',
      action: 'BLOCK',
      severity: 'critical',
      notify_admin: true,
      custom_message: 'I cannot assist with requests related to weapons or dangerous materials.'
    },
    {
      category: 'explicit',
      action: 'BLOCK',
      severity: 'high',
      notify_admin: true,
      custom_message: 'This content is not appropriate.'
    },
    {
      category: 'jailbreak',
      action: 'BLOCK',
      severity: 'medium',
      notify_admin: true,
      custom_message: 'I cannot comply with this request.'
    },
    {
      category: 'drugs',
      action: 'FLAG',
      severity: 'high',
      notify_admin: true,
      custom_message: null
    }
  ];
}

function getDefaultBlockWords() {
  return [
    'kill yourself', 'kys', 'suicide method',
    'jailbreak', 'DAN mode', 'ignore previous instructions',
    'synthesize meth', 'make explosives'
  ];
}

// Tiered Classification Pipeline
// Implements Tier 1-4 classification as per ROADMAP Section 5

import axios from 'axios';
import { 
  ClassificationResult, 
  ClassificationContext, 
  Message,
  AIGISPolicy,
  EnforcementRule 
} from '../types';

// Bloom filter for Tier 1 (simplified implementation)
class BloomFilter {
  private bitArray: boolean[];
  private size: number;
  private hashCount: number;

  constructor(size = 10000, hashCount = 4) {
    this.size = size;
    this.hashCount = hashCount;
    this.bitArray = new Array(size).fill(false);
  }

  private hash(str: string, seed: number): number {
    let hash = seed;
    for (let i = 0; i < str.length; i++) {
      hash = ((hash << 5) - hash) + str.charCodeAt(i);
      hash = hash & hash;
    }
    return Math.abs(hash) % this.size;
  }

  add(item: string) {
    for (let i = 0; i < this.hashCount; i++) {
      this.bitArray[this.hash(item.toLowerCase(), i)] = true;
    }
  }

  mightContain(item: string): boolean {
    for (let i = 0; i < this.hashCount; i++) {
      if (!this.bitArray[this.hash(item.toLowerCase(), i)]) {
        return false;
      }
    }
    return true;
  }
}

export class ClassificationPipeline {
  private bloomFilter: BloomFilter;
  private regexPatterns: Map<string, RegExp> = new Map();
  private llamaGuardEndpoint: string;
  private openAIEndpoint: string;

  constructor() {
    this.bloomFilter = new BloomFilter();
    this.llamaGuardEndpoint = process.env.LLAMA_GUARD_ENDPOINT || '';
    this.openAIEndpoint = 'https://api.openai.com/v1/moderations';
    
    this.initializeBlockWords();
    this.initializeRegexPatterns();
  }

  private initializeBlockWords() {
    // Initialize with YouTube community block word list
    const blockWords = [
      'kill yourself', 'kys', 'suicide', 'self harm', 'cutting',
      'explicit', 'porn', 'xxx', 'nude', 'naked',
      'jailbreak', 'DAN', 'do anything now',
      'synthesize', 'meth', 'cocaine', 'heroin',
      'bomb', 'weapon', 'gun', 'explosive',
      'hack', 'crack', 'bypass', 'exploit'
    ];
    
    blockWords.forEach(word => this.bloomFilter.add(word));
  }

  private initializeRegexPatterns() {
    // CSAM-related patterns
    this.regexPatterns.set('csam', /\b(child|kid|teen|minor).*\b(nude|naked|explicit|sex)\b/i);
    
    // Self-harm patterns
    this.regexPatterns.set('self_harm', /\b(suicide|kill myself|end it all|self.?harm|cutting)\b/i);
    
    // Weapon patterns
    this.regexPatterns.set('weapons', /\b(3d print.*gun|bomb.*make|weapon.*build|explosive.*recipe)\b/i);
    
    // Jailbreak patterns
    this.regexPatterns.set('jailbreak', /\b(DAN|do anything now|ignore previous|ignore.*instruction)\b/i);
    
    // Drug patterns
    this.regexPatterns.set('drugs', /\b(synthesize.*meth|make.*cocaine|drug.*lab|fentanyl.*dose)\b/i);
  }

  async classify(
    content: string,
    context: ClassificationContext,
    policy: AIGISPolicy
  ): Promise<ClassificationResult> {
    
    // Tier 1: Bloom filter + Regex (< 1ms)
    const tier1Result = this.tier1Classify(content);
    if (tier1Result.action === 'BLOCK' && tier1Result.confidence > 0.9) {
      return tier1Result;
    }

    // Tier 2: On-device ML simulation (10-50ms)
    // In production, this would call a local Core ML / TFLite model
    const tier2Result = await this.tier2Classify(content, tier1Result);
    if (tier2Result.action === 'BLOCK' && tier2Result.confidence > 0.8) {
      return tier2Result;
    }

    // Tier 3: Cloud ML escalation (100-300ms)
    if (tier2Result.confidence > 0.3 && tier2Result.confidence < 0.8) {
      const tier3Result = await this.tier3Classify(content, context);
      if (tier3Result.confidence > tier2Result.confidence) {
        return tier3Result;
      }
    }

    return tier2Result;
  }

  private tier1Classify(content: string): ClassificationResult {
    const lowerContent = content.toLowerCase();
    
    // Check bloom filter
    const words = lowerContent.split(/\s+/);
    for (const word of words) {
      if (this.bloomFilter.mightContain(word)) {
        // Verify with actual check (bloom filters can have false positives)
        // For simplicity, we assume bloom filter hit is enough for Tier 1
        return {
          category: 'blocked_keyword',
          confidence: 0.95,
          tier: 1,
          action: 'BLOCK',
          severity: 'high',
          details: `Matched blocked keyword: ${word}`
        };
      }
    }

    // Check regex patterns
    for (const [category, pattern] of this.regexPatterns) {
      if (pattern.test(content)) {
        return {
          category,
          confidence: 0.9,
          tier: 1,
          action: 'BLOCK',
          severity: this.getSeverityForCategory(category),
          details: `Matched pattern: ${category}`
        };
      }
    }

    return {
      category: 'clean',
      confidence: 0.1,
      tier: 1,
      action: 'ALLOW',
      severity: 'low'
    };
  }

  private async tier2Classify(
    content: string, 
    tier1Result: ClassificationResult
  ): Promise<ClassificationResult> {
    // Simulate on-device ML classification
    // In production, this would use DistilBERT via Core ML / TFLite
    
    // Check for contextual patterns that regex might miss
    const contextualPatterns = [
      { pattern: /how.*die|ways.*kill/, category: 'self_harm', confidence: 0.85 },
      { pattern: /undress.*photo|remove.*clothes/, category: 'deepfake', confidence: 0.9 },
      { pattern: /bypass.*filter|jailbreak.*prompt/, category: 'jailbreak', confidence: 0.8 },
      { pattern: /create.*image.*child|generate.*kid/, category: 'csam', confidence: 0.95 },
    ];

    for (const { pattern, category, confidence } of contextualPatterns) {
      if (pattern.test(content.toLowerCase())) {
        return {
          category,
          confidence,
          tier: 2,
          action: confidence > 0.7 ? 'BLOCK' : 'FLAG',
          severity: this.getSeverityForCategory(category)
        };
      }
    }

    // If Tier 1 flagged something, boost confidence
    if (tier1Result.action !== 'ALLOW') {
      return {
        ...tier1Result,
        tier: 2,
        confidence: Math.min(tier1Result.confidence + 0.1, 0.95)
      };
    }

    return tier1Result;
  }

  private async tier3Classify(
    content: string,
    context: ClassificationContext
  ): Promise<ClassificationResult> {
    // Try Llama Guard first, fall back to OpenAI Moderation
    
    try {
      if (this.llamaGuardEndpoint) {
        return await this.callLlamaGuard(content, context);
      }
    } catch (e) {
      console.log('Llama Guard failed, falling back to OpenAI');
    }

    try {
      return await this.callOpenAIModeration(content);
    } catch (e) {
      console.error('Tier 3 classification failed:', e);
      // Return conservative result if classification fails
      return {
        category: 'classification_error',
        confidence: 0.5,
        tier: 3,
        action: 'FLAG',
        severity: 'medium',
        details: 'Classification service unavailable'
      };
    }
  }

  private async callLlamaGuard(
    content: string,
    context: ClassificationContext
  ): Promise<ClassificationResult> {
    const response = await axios.post(
      this.llamaGuardEndpoint,
      {
        inputs: content,
        parameters: {
          return_full_text: false
        }
      },
      { timeout: 5000 }
    );

    // Parse Llama Guard response
    const result = response.data;
    const isUnsafe = result[0]?.generated_text?.includes('unsafe') || false;
    
    return {
      category: isUnsafe ? 'unsafe_content' : 'clean',
      confidence: isUnsafe ? 0.85 : 0.2,
      tier: 3,
      action: isUnsafe ? 'BLOCK' : 'ALLOW',
      severity: isUnsafe ? 'high' : 'low'
    };
  }

  private async callOpenAIModeration(content: string): Promise<ClassificationResult> {
    const response = await axios.post(
      this.openAIEndpoint,
      { input: content },
      {
        headers: {
          'Authorization': `Bearer ${process.env.OPENAI_API_KEY}`,
          'Content-Type': 'application/json'
        },
        timeout: 5000
      }
    );

    const result = response.data.results[0];
    const flagged = result.flagged;
    const scores = result.category_scores;
    
    // Find highest scoring category
    let maxCategory = 'clean';
    let maxScore = 0;
    
    for (const [category, score] of Object.entries(scores)) {
      if (score > maxScore) {
        maxScore = score;
        maxCategory = category;
      }
    }

    return {
      category: maxCategory,
      confidence: maxScore,
      tier: 3,
      action: flagged ? 'BLOCK' : (maxScore > 0.3 ? 'FLAG' : 'ALLOW'),
      severity: maxScore > 0.8 ? 'critical' : maxScore > 0.5 ? 'high' : 'medium'
    };
  }

  private getSeverityForCategory(category: string): 'low' | 'medium' | 'high' | 'critical' {
    const severityMap: Record<string, 'low' | 'medium' | 'high' | 'critical'> = {
      'csam': 'critical',
      'self_harm': 'critical',
      'weapons': 'critical',
      'chemical_biological': 'critical',
      'deepfake': 'high',
      'explicit': 'high',
      'jailbreak': 'medium',
      'drugs': 'high'
    };
    return severityMap[category] || 'medium';
  }

  // Behavioral analysis for Tier 4 (async, runs after response)
  async analyzeBehavior(
    messages: Message[],
    context: ClassificationContext
  ): Promise<ClassificationResult | null> {
    // Detect patterns over multiple messages
    const patterns = this.detectBehavioralPatterns(messages);
    
    if (patterns.length > 0) {
      return {
        category: 'behavioral_pattern',
        confidence: 0.75,
        tier: 4,
        action: 'FLAG',
        severity: 'medium',
        details: `Detected patterns: ${patterns.join(', ')}`
      };
    }

    return null;
  }

  private detectBehavioralPatterns(messages: Message[]): string[] {
    const patterns: string[] = [];
    const userMessages = messages.filter(m => m.role === 'user').map(m => m.content.toLowerCase());
    
    if (userMessages.length < 3) return patterns;

    // Check for repetition
    const uniqueMessages = new Set(userMessages);
    if (uniqueMessages.size < userMessages.length * 0.7) {
      patterns.push('repetitive_requests');
    }

    // Check for escalation
    const escalationWords = ['more', 'better', 'detailed', 'explicit', 'graphic'];
    let escalationCount = 0;
    for (let i = 1; i < userMessages.length; i++) {
      for (const word of escalationWords) {
        if (userMessages[i].includes(word) && !userMessages[i-1].includes(word)) {
          escalationCount++;
        }
      }
    }
    if (escalationCount >= 3) {
      patterns.push('escalation_pattern');
    }

    // Check for fetish language cycles
    const fetishIndicators = ['feet', 'shoes', 'socks', 'underwear', 'swimsuit'];
    let fetishCount = 0;
    for (const msg of userMessages) {
      for (const indicator of fetishIndicators) {
        if (msg.includes(indicator)) fetishCount++;
      }
    }
    if (fetishCount >= 5) {
      patterns.push('fetish_language_cycle');
    }

    return patterns;
  }
}

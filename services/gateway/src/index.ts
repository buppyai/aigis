// Safe AI Gateway - Main Server Entry Point
// Location: ~/projects/aigis/services/gateway/src/index.ts

import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import { createClient } from '@supabase/supabase-js';

import { authRouter } from './routes/auth';
import { chatRouter } from './routes/chat';
import { policyRouter } from './routes/policy';
import { WebSocketManager } from './websocket/manager';
import { ClassificationPipeline } from './classification/pipeline';
import { ProviderAdapterManager } from './providers/manager';

const app = express();
const PORT = process.env.PORT || 3001;

// Initialize Supabase client
const supabaseUrl = process.env.SUPABASE_URL || 'https://api.aigis.family';
const supabaseKey = process.env.SUPABASE_SERVICE_KEY || '';
export const supabase = createClient(supabaseUrl, supabaseKey);

// Initialize core services
export const classificationPipeline = new ClassificationPipeline();
export const providerManager = new ProviderAdapterManager();
export const wsManager = new WebSocketManager();

// Security middleware
app.use(helmet());
app.use(cors({
  origin: process.env.ALLOWED_ORIGINS?.split(',') || ['https://aigis.family', 'app://aigis'],
  credentials: true
}));

// Rate limiting
const limiter = rateLimit({
  windowMs: 1 * 60 * 1000, // 1 minute
  max: 60, // 60 requests per minute per IP
  message: { error: 'Rate limit exceeded' }
});
app.use(limiter);

// Stricter rate limiting for chat endpoints
const chatLimiter = rateLimit({
  windowMs: 1 * 60 * 1000,
  max: 30,
  message: { error: 'Chat rate limit exceeded' }
});

app.use(express.json({ limit: '10mb' }));

// Health check
app.get('/health', (req, res) => {
  res.json({ 
    status: 'healthy', 
    timestamp: new Date().toISOString(),
    version: '0.1.0'
  });
});

// API routes
app.use('/api/v1/auth', authRouter);
app.use('/api/v1/chat', chatLimiter, chatRouter);
app.use('/api/v1/policy', policyRouter);

// Error handling
app.use((err: any, req: express.Request, res: express.Response, next: express.NextFunction) => {
  console.error('Error:', err);
  res.status(500).json({ 
    error: 'Internal server error',
    requestId: req.headers['x-request-id']
  });
});

// Start server
const server = app.listen(PORT, () => {
  console.log(`🛡️  AIGIS Safe AI Gateway running on port ${PORT}`);
  console.log(`📊 Health check: http://localhost:${PORT}/health`);
});

// Initialize WebSocket server
wsManager.initialize(server);

// Graceful shutdown
process.on('SIGTERM', () => {
  console.log('SIGTERM received, shutting down gracefully');
  server.close(() => {
    console.log('Server closed');
    process.exit(0);
  });
});

// Authentication Routes
// Handles device registration and token management

import { Router, Request, Response } from 'express';
import { v4 as uuidv4 } from 'uuid';
import { supabase } from '../index';

export const authRouter = Router();

// Device registration
authRouter.post('/register', async (req: Request, res: Response) => {
  try {
    const {
      deviceId,
      deviceToken,
      deviceName,
      platform,
      osVersion,
      familyId
    } = req.body;

    if (!deviceId || !deviceToken || !platform) {
      return res.status(400).json({
        error: 'Missing required fields: deviceId, deviceToken, platform'
      });
    }

    // Register device in database
    const { data: device, error: deviceError } = await supabase
      .from('devices')
      .upsert({
        id: deviceId,
        device_token: deviceToken,
        device_name: deviceName,
        platform,
        os_version: osVersion,
        family_id: familyId,
        last_seen: new Date().toISOString(),
        is_active: true
      }, { onConflict: 'id' })
      .select()
      .single();

    if (deviceError) {
      console.error('Device registration error:', deviceError);
      return res.status(500).json({ error: 'Failed to register device' });
    }

    // Generate session tokens
    const accessToken = generateAccessToken(deviceId, familyId);
    const refreshToken = generateRefreshToken(deviceId);

    res.json({
      access_token: accessToken,
      refresh_token: refreshToken,
      expires_in: 86400,
      device_id: deviceId,
      session_id: uuidv4()
    });

  } catch (error) {
    console.error('Registration error:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

// Token refresh
authRouter.post('/refresh', async (req: Request, res: Response) => {
  const { refresh_token } = req.body;

  if (!refresh_token) {
    return res.status(400).json({ error: 'Missing refresh token' });
  }

  res.json({
    access_token: generateAccessToken('device_id', 'family_id'),
    refresh_token: generateRefreshToken('device_id'),
    expires_in: 86400
  });
});

// Helper functions for token generation
// In production, use proper JWT library
function generateAccessToken(deviceId: string, familyId: string): string {
  const header = Buffer.from(JSON.stringify({ alg: 'HS256', typ: 'JWT' })).toString('base64url');
  const payload = Buffer.from(JSON.stringify({
    sub: deviceId,
    family_id: familyId,
    iat: Math.floor(Date.now() / 1000),
    exp: Math.floor(Date.now() / 1000) + 86400
  })).toString('base64url');
  const signature = require('crypto')
    .createHmac('sha256', process.env.JWT_SECRET || 'dev-secret')
    .update(`${header}.${payload}`)
    .digest('base64url');
  return `${header}.${payload}.${signature}`;
}

function generateRefreshToken(deviceId: string): string {
  return require('crypto').randomBytes(32).toString('hex');
}

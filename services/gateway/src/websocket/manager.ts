// WebSocket Manager
// Handles real-time admin notifications and device commands

import { Server as HTTPServer } from 'http';
import { WebSocketServer, WebSocket } from 'ws';
import { supabase } from '../index';

interface ConnectedClient {
  ws: WebSocket;
  type: 'device' | 'admin';
  familyId?: string;
  deviceId?: string;
  userId?: string;
}

export class WebSocketManager {
  private wss: WebSocketServer | null = null;
  private clients: Map<string, ConnectedClient> = new Map();

  initialize(server: HTTPServer) {
    this.wss = new WebSocketServer({ server, path: '/ws' });

    this.wss.on('connection', (ws: WebSocket, req) => {
      const clientId = this.generateClientId();
      console.log(`WebSocket connected: ${clientId}`);

      // Parse query parameters for authentication
      const url = new URL(req.url || '', `http://${req.headers.host}`);
      const token = url.searchParams.get('token');
      const type = url.searchParams.get('type') as 'device' | 'admin';

      // Store client
      this.clients.set(clientId, { ws, type: type || 'device' });

      // Authenticate
      this.authenticateClient(clientId, token).catch(console.error);

      // Handle messages
      ws.on('message', (data) => {
        this.handleMessage(clientId, data.toString());
      });

      // Handle close
      ws.on('close', () => {
        console.log(`WebSocket disconnected: ${clientId}`);
        this.clients.delete(clientId);
      });

      // Send welcome
      ws.send(JSON.stringify({
        type: 'CONNECTED',
        clientId,
        timestamp: new Date().toISOString()
      }));
    });

    console.log('WebSocket server initialized on /ws');
  }

  private async authenticateClient(clientId: string, token: string | null) {
    if (!token) return;

    try {
      // Verify JWT and get user info
      const { data: { user }, error } = await supabase.auth.getUser(token);
      
      if (error || !user) {
        this.sendToClient(clientId, {
          type: 'AUTH_ERROR',
          message: 'Invalid token'
        });
        return;
      }

      const client = this.clients.get(clientId);
      if (client) {
        client.userId = user.id;
        client.familyId = user.user_metadata?.family_id;
        client.deviceId = user.user_metadata?.device_id;
      }

      this.sendToClient(clientId, {
        type: 'AUTH_SUCCESS',
        userId: user.id
      });

    } catch (e) {
      console.error('WebSocket auth error:', e);
    }
  }

  private handleMessage(clientId: string, data: string) {
    try {
      const message = JSON.parse(data);
      const client = this.clients.get(clientId);

      switch (message.type) {
        case 'HEARTBEAT':
          this.sendToClient(clientId, {
            type: 'HEARTBEAT_ACK',
            timestamp: new Date().toISOString()
          });
          break;

        case 'FREEZE_DEVICE':
          // Admin command to freeze device
          if (client?.type === 'admin' && message.deviceId) {
            this.sendToDevice(message.deviceId, {
              type: 'FREEZE',
              reason: message.reason,
              issuedBy: client.userId
            });
          }
          break;

        case 'UNFREEZE_DEVICE':
          if (client?.type === 'admin' && message.deviceId) {
            this.sendToDevice(message.deviceId, {
              type: 'UNFREEZE',
              issuedBy: client.userId
            });
          }
          break;

        case 'POLICY_UPDATE':
          // Notify devices of policy update
          if (client?.type === 'admin' && message.familyId) {
            this.broadcastToFamily(message.familyId, {
              type: 'POLICY_UPDATE',
              policyId: message.policyId,
              timestamp: new Date().toISOString()
            });
          }
          break;

        default:
          console.log('Unknown message type:', message.type);
      }

    } catch (e) {
      console.error('WebSocket message error:', e);
    }
  }

  private sendToClient(clientId: string, message: any) {
    const client = this.clients.get(clientId);
    if (client?.ws.readyState === WebSocket.OPEN) {
      client.ws.send(JSON.stringify(message));
    }
  }

  private sendToDevice(deviceId: string, message: any) {
    for (const [_, client] of this.clients) {
      if (client.deviceId === deviceId && client.ws.readyState === WebSocket.OPEN) {
        client.ws.send(JSON.stringify(message));
      }
    }
  }

  private broadcastToFamily(familyId: string, message: any) {
    for (const [_, client] of this.clients) {
      if (client.familyId === familyId && client.ws.readyState === WebSocket.OPEN) {
        client.ws.send(JSON.stringify(message));
      }
    }
  }

  // Public method to send admin notifications
  notifyAdmin(familyId: string, notification: any) {
    for (const [_, client] of this.clients) {
      if (client.familyId === familyId && 
          client.type === 'admin' && 
          client.ws.readyState === WebSocket.OPEN) {
        client.ws.send(JSON.stringify({
          type: 'ADMIN_NOTIFICATION',
          ...notification,
          timestamp: new Date().toISOString()
        }));
      }
    }
  }

  private generateClientId(): string {
    return `ws_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
  }
}

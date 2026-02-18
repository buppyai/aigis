-- AIGIS Supabase Database Schema and RLS Policies
-- Run this in the Supabase SQL Editor

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================
-- TABLES
-- ============================================

-- Devices table: Stores registered devices
CREATE TABLE IF NOT EXISTS devices (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    device_id TEXT UNIQUE NOT NULL,              -- iOS identifierForVendor
    device_token TEXT,                           -- Push notification token
    device_name TEXT NOT NULL,
    platform TEXT NOT NULL DEFAULT 'iOS',
    os_version TEXT,
    user_id UUID REFERENCES auth.users(id),      -- Nullable for initial registration
    is_active BOOLEAN DEFAULT true,
    last_seen TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Policies table: Stores protection policies
CREATE TABLE IF NOT EXISTS policies (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL,
    description TEXT,
    created_by UUID REFERENCES auth.users(id),
    organization_id UUID,
    is_template BOOLEAN DEFAULT false,           -- Template policies for reuse
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    configuration JSONB NOT NULL                 -- Policy configuration (see below)
);

-- Device-Policy assignments
CREATE TABLE IF NOT EXISTS device_policies (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    device_id TEXT NOT NULL REFERENCES devices(device_id) ON DELETE CASCADE,
    policy_id UUID NOT NULL REFERENCES policies(id) ON DELETE CASCADE,
    assigned_by UUID REFERENCES auth.users(id),
    assigned_at TIMESTAMPTZ DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true,
    expires_at TIMESTAMPTZ,
    UNIQUE(device_id, policy_id)
);

-- Alerts/Violations table
CREATE TABLE IF NOT EXISTS alerts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    device_id TEXT NOT NULL REFERENCES devices(device_id) ON DELETE CASCADE,
    device_record_id UUID REFERENCES devices(id),
    policy_id UUID REFERENCES policies(id),
    timestamp TIMESTAMPTZ DEFAULT NOW(),
    type TEXT NOT NULL,                          -- blocked_app_opened, blocked_website_visited, etc.
    severity TEXT NOT NULL,                      -- low, medium, high, critical
    details TEXT,
    app_bundle_id TEXT,
    url TEXT,
    metadata JSONB,                              -- Additional data
    created_at TIMESTAMPTZ DEFAULT NOW(),
    synced_at TIMESTAMPTZ
);

-- Device status history for analytics
CREATE TABLE IF NOT EXISTS device_status (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    device_id TEXT NOT NULL REFERENCES devices(device_id) ON DELETE CASCADE,
    device_record_id UUID REFERENCES devices(id),
    timestamp TIMESTAMPTZ DEFAULT NOW(),
    is_online BOOLEAN DEFAULT true,
    battery_level REAL,
    os_version TEXT,
    free_storage BIGINT,
    network_type TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Organizations (for multi-tenant support)
CREATE TABLE IF NOT EXISTS organizations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Organization members
CREATE TABLE IF NOT EXISTS organization_members (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    role TEXT NOT NULL DEFAULT 'member',         -- admin, member, viewer
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(organization_id, user_id)
);

-- ============================================
-- INDEXES
-- ============================================

CREATE INDEX IF NOT EXISTS idx_devices_user_id ON devices(user_id);
CREATE INDEX IF NOT EXISTS idx_devices_device_id ON devices(device_id);
CREATE INDEX IF NOT EXISTS idx_devices_is_active ON devices(is_active);

CREATE INDEX IF NOT EXISTS idx_policies_created_by ON policies(created_by);
CREATE INDEX IF NOT EXISTS idx_policies_organization ON policies(organization_id);
CREATE INDEX IF NOT EXISTS idx_policies_is_template ON policies(is_template);

CREATE INDEX IF NOT EXISTS idx_device_policies_device ON device_policies(device_id);
CREATE INDEX IF NOT EXISTS idx_device_policies_policy ON device_policies(policy_id);
CREATE INDEX IF NOT EXISTS idx_device_policies_is_active ON device_policies(is_active);

CREATE INDEX IF NOT EXISTS idx_alerts_device ON alerts(device_id);
CREATE INDEX IF NOT EXISTS idx_alerts_timestamp ON alerts(timestamp);
CREATE INDEX IF NOT EXISTS idx_alerts_type ON alerts(type);
CREATE INDEX IF NOT EXISTS idx_alerts_severity ON alerts(severity);

CREATE INDEX IF NOT EXISTS idx_device_status_device ON device_status(device_id);
CREATE INDEX IF NOT EXISTS idx_device_status_timestamp ON device_status(timestamp);

-- GIN index for JSONB queries
CREATE INDEX IF NOT EXISTS idx_policies_configuration ON policies USING GIN (configuration);

-- ============================================
-- RLS POLICIES
-- ============================================

-- Enable RLS on all tables
ALTER TABLE devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE alerts ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_status ENABLE ROW LEVEL SECURITY;
ALTER TABLE organizations ENABLE ROW LEVEL SECURITY;
ALTER TABLE organization_members ENABLE ROW LEVEL SECURITY;

-- ============================================
-- DEVICES POLICIES
-- ============================================

-- Devices can be read by:
-- 1. The authenticated user who owns the device
-- 2. Admins of the organization the device belongs to
CREATE POLICY devices_select_own ON devices
    FOR SELECT
    USING (
        auth.uid() = user_id
        OR EXISTS (
            SELECT 1 FROM organization_members om
            WHERE om.organization_id = devices.organization_id
            AND om.user_id = auth.uid()
            AND om.role = 'admin'
        )
    );

-- Devices can be inserted by anyone (for initial registration)
-- The device_id acts as a pre-shared key
CREATE POLICY devices_insert_anon ON devices
    FOR INSERT
    WITH CHECK (true);

-- Devices can be updated by:
-- 1. The device itself (using device_id matching)
-- 2. The authenticated user who owns the device
CREATE POLICY devices_update_own ON devices
    FOR UPDATE
    USING (
        device_id = current_setting('app.device_id', true)
        OR auth.uid() = user_id
    )
    WITH CHECK (
        device_id = current_setting('app.device_id', true)
        OR auth.uid() = user_id
    );

-- Devices can be deleted only by the owner
CREATE POLICY devices_delete_own ON devices
    FOR DELETE
    USING (auth.uid() = user_id);

-- ============================================
-- POLICIES TABLE POLICIES
-- ============================================

-- Policies can be read by:
-- 1. The creator
-- 2. Organization members (for org policies)
-- 3. Anyone (for templates)
-- 4. Devices that have the policy assigned
CREATE POLICY policies_select ON policies
    FOR SELECT
    USING (
        auth.uid() = created_by
        OR is_template = true
        OR EXISTS (
            SELECT 1 FROM organization_members om
            WHERE om.organization_id = policies.organization_id
            AND om.user_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM device_policies dp
            JOIN devices d ON dp.device_id = d.device_id
            WHERE dp.policy_id = policies.id
            AND (
                d.device_id = current_setting('app.device_id', true)
                OR d.user_id = auth.uid()
            )
        )
    );

-- Policies can be inserted by authenticated users
CREATE POLICY policies_insert_auth ON policies
    FOR INSERT
    WITH CHECK (auth.uid() = created_by);

-- Policies can be updated by creator or org admins
CREATE POLICY policies_update_owner ON policies
    FOR UPDATE
    USING (
        auth.uid() = created_by
        OR EXISTS (
            SELECT 1 FROM organization_members om
            WHERE om.organization_id = policies.organization_id
            AND om.user_id = auth.uid()
            AND om.role = 'admin'
        )
    );

-- Policies can be deleted by creator
CREATE POLICY policies_delete_owner ON policies
    FOR DELETE
    USING (auth.uid() = created_by);

-- ============================================
-- DEVICE_POLICIES POLICIES
-- ============================================

-- Device policies can be read by device owner or policy creator
CREATE POLICY device_policies_select ON device_policies
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM devices d
            WHERE d.device_id = device_policies.device_id
            AND (d.user_id = auth.uid() OR d.device_id = current_setting('app.device_id', true))
        )
        OR EXISTS (
            SELECT 1 FROM policies p
            WHERE p.id = device_policies.policy_id
            AND p.created_by = auth.uid()
        )
    );

-- Device policies can be inserted by policy creator or device owner
CREATE POLICY device_policies_insert ON device_policies
    FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM devices d
            WHERE d.device_id = device_policies.device_id
            AND d.user_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM policies p
            WHERE p.id = device_policies.policy_id
            AND p.created_by = auth.uid()
        )
    );

-- Device policies can be updated by device owner or policy creator
CREATE POLICY device_policies_update ON device_policies
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM devices d
            WHERE d.device_id = device_policies.device_id
            AND d.user_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM policies p
            WHERE p.id = device_policies.policy_id
            AND p.created_by = auth.uid()
        )
    );

-- ============================================
-- ALERTS POLICIES
-- ============================================

-- Alerts can be read by device owner
CREATE POLICY alerts_select_owner ON alerts
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM devices d
            WHERE d.device_id = alerts.device_id
            AND d.user_id = auth.uid()
        )
    );

-- Alerts can be inserted by the device itself
CREATE POLICY alerts_insert_device ON alerts
    FOR INSERT
    WITH CHECK (
        device_id = current_setting('app.device_id', true)
    );

-- Alerts cannot be updated (immutable log)
-- Alerts can be deleted only by device owner
CREATE POLICY alerts_delete_owner ON alerts
    FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM devices d
            WHERE d.device_id = alerts.device_id
            AND d.user_id = auth.uid()
        )
    );

-- ============================================
-- DEVICE_STATUS POLICIES
-- ============================================

-- Device status can be read by device owner
CREATE POLICY device_status_select_owner ON device_status
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM devices d
            WHERE d.device_id = device_status.device_id
            AND d.user_id = auth.uid()
        )
    );

-- Device status can be inserted by the device
CREATE POLICY device_status_insert_device ON device_status
    FOR INSERT
    WITH CHECK (
        device_id = current_setting('app.device_id', true)
    );

-- Device status cannot be updated or deleted (immutable history)

-- ============================================
-- ORGANIZATIONS POLICIES
-- ============================================

-- Organizations can be read by members
CREATE POLICY organizations_select_members ON organizations
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM organization_members om
            WHERE om.organization_id = organizations.id
            AND om.user_id = auth.uid()
        )
    );

-- Organizations can be inserted by authenticated users
CREATE POLICY organizations_insert_auth ON organizations
    FOR INSERT
    WITH CHECK (true);

-- Organizations can be updated by admins
CREATE POLICY organizations_update_admins ON organizations
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM organization_members om
            WHERE om.organization_id = organizations.id
            AND om.user_id = auth.uid()
            AND om.role = 'admin'
        )
    );

-- ============================================
-- ORGANIZATION_MEMBERS POLICIES
-- ============================================

-- Members can be read by organization members
CREATE POLICY org_members_select ON organization_members
    FOR SELECT
    USING (
        organization_id IN (
            SELECT organization_id FROM organization_members
            WHERE user_id = auth.uid()
        )
    );

-- Members can be added by org admins
CREATE POLICY org_members_insert_admins ON organization_members
    FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM organization_members om
            WHERE om.organization_id = organization_members.organization_id
            AND om.user_id = auth.uid()
            AND om.role = 'admin'
        )
    );

-- Members can be updated/removed by admins
CREATE POLICY org_members_update_admins ON organization_members
    FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM organization_members om
            WHERE om.organization_id = organization_members.organization_id
            AND om.user_id = auth.uid()
            AND om.role = 'admin'
        )
    );

-- ============================================
-- FUNCTIONS
-- ============================================

-- Function to update the updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Create triggers for updated_at
CREATE TRIGGER devices_updated_at BEFORE UPDATE ON devices
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER policies_updated_at BEFORE UPDATE ON policies
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER organizations_updated_at BEFORE UPDATE ON organizations
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Function to get current policy for a device
CREATE OR REPLACE FUNCTION get_device_policy(device_id_param TEXT)
RETURNS TABLE (
    policy_id UUID,
    policy_name TEXT,
    configuration JSONB,
    assigned_at TIMESTAMPTZ
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.id,
        p.name,
        p.configuration,
        dp.assigned_at
    FROM device_policies dp
    JOIN policies p ON dp.policy_id = p.id
    WHERE dp.device_id = device_id_param
    AND dp.is_active = true
    AND (dp.expires_at IS NULL OR dp.expires_at > NOW())
    ORDER BY dp.assigned_at DESC
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

-- Function to log device status
CREATE OR REPLACE FUNCTION log_device_status(
    device_id_param TEXT,
    is_online_param BOOLEAN,
    battery_level_param REAL,
    os_version_param TEXT
)
RETURNS VOID AS $$
BEGIN
    INSERT INTO device_status (device_id, is_online, battery_level, os_version)
    VALUES (device_id_param, is_online_param, battery_level_param, os_version_param);
    
    UPDATE devices 
    SET last_seen = NOW() 
    WHERE device_id = device_id_param;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- REALTIME SUBSCRIPTIONS
-- ============================================

-- Enable realtime for tables that need it
ALTER PUBLICATION supabase_realtime ADD TABLE device_policies;
ALTER PUBLICATION supabase_realtime ADD TABLE policies;

-- ============================================
-- SAMPLE DATA (Optional - for testing)
-- ============================================

-- Insert default child-safe policy template
INSERT INTO policies (name, description, is_template, configuration)
VALUES (
    'Child Safe Default',
    'Blocks all AI apps and requires Safe AI Portal',
    true,
    '{
        "blocked_apps": [
            "com.openai.chatgpt",
            "com.anthropic.claude",
            "com.google.bard",
            "com.deepseek.chat",
            "com.microsoft.copilot",
            "com.perplexity.ai",
            "com.character.ai"
        ],
        "allowed_apps_only": false,
        "allowed_apps": [],
        "blocked_domains": [
            "chat.openai.com",
            "chatgpt.com",
            "claude.ai",
            "gemini.google.com",
            "deepseek.com",
            "copilot.microsoft.com",
            "perplexity.ai",
            "character.ai",
            "poe.com",
            "huggingface.co"
        ],
        "allowed_domains_only": false,
        "allowed_domains": [],
        "schedule": {
            "enabled": true,
            "time_windows": [
                {
                    "start_hour": 21,
                    "start_minute": 0,
                    "end_hour": 7,
                    "end_minute": 0
                }
            ],
            "days_of_week": [1, 2, 3, 4, 5, 6, 7]
        },
        "block_ai_apps": true,
        "require_safe_ai_portal": true,
        "enforcement_level": "strict"
    }'::jsonb
)
ON CONFLICT DO NOTHING;

-- Insert teen policy template
INSERT INTO policies (name, description, is_template, configuration)
VALUES (
    'Teen Default',
    'Allows AI apps with monitoring through Safe AI Portal',
    true,
    '{
        "blocked_apps": [],
        "allowed_apps_only": false,
        "allowed_apps": [],
        "blocked_domains": [],
        "allowed_domains_only": false,
        "allowed_domains": [],
        "schedule": {
            "enabled": true,
            "time_windows": [
                {
                    "start_hour": 22,
                    "start_minute": 0,
                    "end_hour": 6,
                    "end_minute": 30
                }
            ],
            "days_of_week": [1, 2, 3, 4, 5, 6, 7]
        },
        "block_ai_apps": false,
        "require_safe_ai_portal": true,
        "enforcement_level": "standard"
    }'::jsonb
)
ON CONFLICT DO NOTHING;

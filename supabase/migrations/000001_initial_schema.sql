-- AIGIS Database Schema
-- Phase 0: Foundations
-- 
-- Design principles:
-- - Row Level Security (RLS) for multi-tenant isolation
-- - Immutable audit logs
-- - Data minimization: store hashes, not raw content
-- - COPPA compliance fields

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- FAMILIES (Multi-tenant root)
-- ============================================================================

CREATE TABLE families (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL CHECK (length(name) > 0 AND length(name) <= 255),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    
    -- COPPA compliance
    coppa_consent_verified BOOLEAN NOT NULL DEFAULT FALSE,
    coppa_consent_method TEXT NOT NULL DEFAULT 'not_verified' 
        CHECK (coppa_consent_method IN ('credit_card', 'video_call', 'government_id', 'not_verified')),
    coppa_consent_verified_at TIMESTAMPTZ,
    coppa_consent_verified_by UUID REFERENCES auth.users(id),
    
    -- Safety/consent tracking
    monitoring_consent_type TEXT CHECK (monitoring_consent_type IN ('parental', 'partner_mutual', 'organizational')),
    consent_granted_at TIMESTAMPTZ,
    consent_granted_by UUID REFERENCES auth.users(id)
);

-- RLS: Users can only see their own family
ALTER TABLE families ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view their family" ON families
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = families.id 
            AND family_members.user_id = auth.uid()
        )
    );

CREATE POLICY "Family owners can update their family" ON families
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = families.id 
            AND family_members.user_id = auth.uid()
            AND family_members.role = 'owner'
        )
    );

-- ============================================================================
-- FAMILY MEMBERS (Users within a family)
-- ============================================================================

CREATE TABLE family_members (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    family_id UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    role TEXT NOT NULL CHECK (role IN ('owner', 'guardian', 'child', 'read_only_guardian')),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    
    -- Permissions
    can_view_audit_log BOOLEAN NOT NULL DEFAULT FALSE,
    can_manage_devices BOOLEAN NOT NULL DEFAULT FALSE,
    can_manage_policies BOOLEAN NOT NULL DEFAULT FALSE,
    
    UNIQUE(family_id, user_id)
);

CREATE INDEX idx_family_members_family_id ON family_members(family_id);
CREATE INDEX idx_family_members_user_id ON family_members(user_id);

ALTER TABLE family_members ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Family members can view their family" ON family_members
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM family_members fm 
            WHERE fm.family_id = family_members.family_id 
            AND fm.user_id = auth.uid()
        )
    );

CREATE POLICY "Owners and guardians can manage members" ON family_members
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM family_members fm 
            WHERE fm.family_id = family_members.family_id 
            AND fm.user_id = auth.uid()
            AND fm.role IN ('owner', 'guardian')
        )
    );

-- ============================================================================
-- CHILD PROFILES
-- ============================================================================

CREATE TABLE child_profiles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    family_id UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    display_name TEXT NOT NULL CHECK (length(display_name) > 0 AND length(display_name) <= 255),
    age INTEGER CHECK (age >= 0 AND age <= 17),
    avatar_url TEXT,
    time_zone TEXT NOT NULL DEFAULT 'America/Los_Angeles',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_child_profiles_family_id ON child_profiles(family_id);

ALTER TABLE child_profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Family members can view child profiles" ON child_profiles
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = child_profiles.family_id 
            AND family_members.user_id = auth.uid()
        )
    );

CREATE POLICY "Guardians can manage child profiles" ON child_profiles
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = child_profiles.family_id 
            AND family_members.user_id = auth.uid()
            AND family_members.role IN ('owner', 'guardian')
        )
    );

-- ============================================================================
-- DEVICES
-- ============================================================================

CREATE TABLE devices (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    family_id UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    child_profile_id UUID NOT NULL REFERENCES child_profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL CHECK (length(name) > 0 AND length(name) <= 255),
    platform TEXT NOT NULL CHECK (platform IN ('ios', 'android', 'windows', 'macos', 'linux')),
    enrollment_type TEXT NOT NULL CHECK (enrollment_type IN ('consumer', 'managed_mdm', 'device_owner', 'network_perimeter')),
    status TEXT NOT NULL DEFAULT 'offline' CHECK (status IN ('online', 'offline', 'frozen', 'safe_mode')),
    
    -- Sync tracking
    last_seen_at TIMESTAMPTZ,
    last_policy_sync_at TIMESTAMPTZ,
    current_policy_version INTEGER,
    
    -- Push notifications
    push_token TEXT,
    push_platform TEXT CHECK (push_platform IN ('fcm', 'apns')),
    
    -- Device info (non-sensitive)
    device_info JSONB DEFAULT '{}'::jsonb,
    
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_devices_family_id ON devices(family_id);
CREATE INDEX idx_devices_child_profile_id ON devices(child_profile_id);
CREATE INDEX idx_devices_status ON devices(status);

ALTER TABLE devices ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Family members can view devices" ON devices
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = devices.family_id 
            AND family_members.user_id = auth.uid()
        )
    );

CREATE POLICY "Guardians can manage devices" ON devices
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = devices.family_id 
            AND family_members.user_id = auth.uid()
            AND family_members.role IN ('owner', 'guardian')
        )
    );

-- ============================================================================
-- POLICY VERSIONS
-- ============================================================================

CREATE TABLE policy_versions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    family_id UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    version_number INTEGER NOT NULL,
    config JSONB NOT NULL DEFAULT '{}'::jsonb,
    active BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID NOT NULL REFERENCES auth.users(id),
    
    UNIQUE(family_id, version_number)
);

CREATE INDEX idx_policy_versions_family_id ON policy_versions(family_id);
CREATE INDEX idx_policy_versions_active ON policy_versions(active) WHERE active = TRUE;

ALTER TABLE policy_versions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Family members can view policy versions" ON policy_versions
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = policy_versions.family_id 
            AND family_members.user_id = auth.uid()
        )
    );

CREATE POLICY "Guardians can manage policy versions" ON policy_versions
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = policy_versions.family_id 
            AND family_members.user_id = auth.uid()
            AND family_members.role IN ('owner', 'guardian')
        )
    );

-- Only one active policy per family
CREATE OR REPLACE FUNCTION enforce_single_active_policy()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.active = TRUE THEN
        UPDATE policy_versions 
        SET active = FALSE 
        WHERE family_id = NEW.family_id 
        AND id != NEW.id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER single_active_policy_trigger
    AFTER INSERT OR UPDATE ON policy_versions
    FOR EACH ROW
    EXECUTE FUNCTION enforce_single_active_policy();

-- ============================================================================
-- VIOLATION EVENTS
-- ============================================================================

CREATE TABLE violation_events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    device_id UUID NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    child_profile_id UUID NOT NULL REFERENCES child_profiles(id) ON DELETE CASCADE,
    family_id UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    
    -- Classification
    category TEXT NOT NULL,
    violation_class TEXT NOT NULL CHECK (violation_class IN ('A', 'B', 'C')),
    confidence NUMERIC(3,2) NOT NULL CHECK (confidence >= 0 AND confidence <= 1),
    
    -- Context (data minimization: hash, don't store raw)
    trigger_text_hash TEXT, -- sha256 of triggering text
    app_package_name TEXT NOT NULL,
    app_name TEXT NOT NULL,
    screenshot_hash TEXT, -- sha256 of screenshot if captured
    
    -- Classification pipeline metadata
    classification_tiers JSONB DEFAULT '[]'::jsonb,
    
    -- Enforcement
    action_taken TEXT NOT NULL,
    action_success BOOLEAN NOT NULL,
    action_timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    
    -- Admin review
    reviewed_by UUID REFERENCES auth.users(id),
    reviewed_at TIMESTAMPTZ,
    review_decision TEXT CHECK (review_decision IN ('confirmed', 'false_positive', 'escalated')),
    review_notes TEXT,
    
    -- Safety valve
    safety_valve_triggered BOOLEAN NOT NULL DEFAULT FALSE,
    safety_valve_resources_shown BOOLEAN NOT NULL DEFAULT FALSE,
    
    -- For efficient querying
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_violation_events_family_id ON violation_events(family_id);
CREATE INDEX idx_violation_events_device_id ON violation_events(device_id);
CREATE INDEX idx_violation_events_timestamp ON violation_events(timestamp);
CREATE INDEX idx_violation_events_category ON violation_events(category);
CREATE INDEX idx_violation_events_reviewed ON violation_events(reviewed_at) WHERE reviewed_at IS NULL;

ALTER TABLE violation_events ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Family members can view violation events" ON violation_events
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = violation_events.family_id 
            AND family_members.user_id = auth.uid()
        )
    );

CREATE POLICY "Guardians can update violation events" ON violation_events
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = violation_events.family_id 
            AND family_members.user_id = auth.uid()
            AND family_members.role IN ('owner', 'guardian')
        )
    );

-- ============================================================================
-- DEVICE COMMANDS
-- ============================================================================

CREATE TABLE device_commands (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    device_id UUID NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    command TEXT NOT NULL CHECK (command IN (
        'freeze_device', 'unfreeze_device', 'shield_app', 'unshield_app',
        'lock_device', 'safe_mode', 'push_policy', 'set_time_limit',
        'block_app', 'request_screenshot', 'wipe_device'
    )),
    payload JSONB DEFAULT '{}'::jsonb,
    priority TEXT NOT NULL DEFAULT 'normal' CHECK (priority IN ('critical', 'high', 'normal', 'low')),
    
    -- Delivery tracking
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'delivered', 'confirmed', 'failed', 'expired')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL,
    delivered_at TIMESTAMPTZ,
    confirmed_at TIMESTAMPTZ,
    failed_at TIMESTAMPTZ,
    failure_reason TEXT,
    
    -- Index for efficient querying by device
    device_status_idx TEXT GENERATED ALWAYS AS (device_id::text || ':' || status) STORED
);

CREATE INDEX idx_device_commands_device_id ON device_commands(device_id);
CREATE INDEX idx_device_commands_status ON device_commands(status);
CREATE INDEX idx_device_commands_pending ON device_commands(device_id, status) WHERE status = 'pending';
CREATE INDEX idx_device_commands_expires ON device_commands(expires_at) WHERE status = 'pending';

ALTER TABLE device_commands ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Family members can view device commands" ON device_commands
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM devices 
            JOIN family_members ON family_members.family_id = devices.family_id
            WHERE devices.id = device_commands.device_id 
            AND family_members.user_id = auth.uid()
        )
    );

CREATE POLICY "Guardians can create device commands" ON device_commands
    FOR INSERT WITH CHECK (
        EXISTS (
            SELECT 1 FROM devices 
            JOIN family_members ON family_members.family_id = devices.family_id
            WHERE devices.id = device_commands.device_id 
            AND family_members.user_id = auth.uid()
            AND family_members.role IN ('owner', 'guardian')
        )
    );

-- Auto-cleanup expired commands
CREATE OR REPLACE FUNCTION cleanup_expired_commands()
RETURNS void AS $$
BEGIN
    UPDATE device_commands 
    SET status = 'expired',
        failed_at = NOW()
    WHERE status = 'pending' 
    AND expires_at < NOW();
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- AUDIT LOG (Immutable)
-- ============================================================================

CREATE TABLE audit_log (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    actor_id UUID NOT NULL REFERENCES auth.users(id),
    actor_role TEXT NOT NULL CHECK (actor_role IN ('owner', 'guardian', 'read_only_guardian', 'system')),
    family_id UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    
    action TEXT NOT NULL CHECK (action IN (
        'policy_created', 'policy_updated', 'policy_activated',
        'device_enrolled', 'device_removed',
        'violation_viewed', 'screenshot_viewed',
        'device_frozen', 'device_unfrozen',
        'app_blocked', 'app_unblocked',
        'time_limit_set',
        'consent_granted', 'consent_revoked',
        'audit_log_exported'
    )),
    
    target_type TEXT NOT NULL CHECK (target_type IN ('device', 'child_profile', 'policy', 'violation', 'family')),
    target_id UUID NOT NULL,
    
    changes JSONB, -- What changed (data minimization)
    ip_address INET,
    user_agent TEXT,
    
    immutable BOOLEAN NOT NULL DEFAULT TRUE
);

-- Partition by month for performance (audit logs grow large)
-- For now, just index heavily
CREATE INDEX idx_audit_log_family_id ON audit_log(family_id);
CREATE INDEX idx_audit_log_timestamp ON audit_log(timestamp);
CREATE INDEX idx_audit_log_actor ON audit_log(actor_id);
CREATE INDEX idx_audit_log_target ON audit_log(target_type, target_id);

ALTER TABLE audit_log ENABLE ROW LEVEL SECURITY;

-- All family members can view audit log (transparency requirement)
CREATE POLICY "Family members can view audit log" ON audit_log
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = audit_log.family_id 
            AND family_members.user_id = auth.uid()
        )
    );

-- Prevent any modifications to audit log (immutable)
CREATE POLICY "Audit log is immutable" ON audit_log
    FOR UPDATE USING (FALSE);

CREATE POLICY "Audit log is append-only" ON audit_log
    FOR DELETE USING (FALSE);

-- ============================================================================
-- DISTRESS SIGNALS (Safety Valve)
-- ============================================================================

CREATE TABLE distress_signals (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    detected_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    device_id UUID NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    trigger_text_hash TEXT NOT NULL, -- Don't store raw distress text
    confidence NUMERIC(3,2) NOT NULL CHECK (confidence >= 0 AND confidence <= 1),
    
    -- Bypass admin notification
    admin_notified BOOLEAN NOT NULL DEFAULT FALSE,
    
    -- Resources shown
    resources_shown JSONB DEFAULT '[]'::jsonb,
    
    -- Optional escalations
    emergency_services_notified BOOLEAN NOT NULL DEFAULT FALSE,
    trusted_third_party_notified BOOLEAN NOT NULL DEFAULT FALSE,
    
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_distress_signals_device_id ON distress_signals(device_id);
CREATE INDEX idx_distress_signals_detected ON distress_signals(detected_at);

-- Only system and safety officers can view (bypasses normal family access)
ALTER TABLE distress_signals ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Only system can view distress signals" ON distress_signals
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM family_members 
            WHERE family_members.family_id = distress_signals.device_id
            AND family_members.user_id = auth.uid()
            AND family_members.role = 'system' -- Special safety role
        )
    );

-- ============================================================================
-- REALTIME SUBSCRIPTIONS
-- ============================================================================

-- Enable realtime for tables that need live updates
ALTER PUBLICATION supabase_realtime ADD TABLE device_commands;
ALTER PUBLICATION supabase_realtime ADD TABLE violation_events;
ALTER PUBLICATION supabase_realtime ADD TABLE devices;

-- ============================================================================
-- TRIGGERS FOR UPDATED_AT
-- ============================================================================

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_families_updated_at BEFORE UPDATE ON families
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_child_profiles_updated_at BEFORE UPDATE ON child_profiles
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_devices_updated_at BEFORE UPDATE ON devices
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- COMMENTS FOR DOCUMENTATION
-- ============================================================================

COMMENT ON TABLE families IS 'Root tenant table. COPPA compliance tracked here.';
COMMENT ON TABLE violation_events IS 'Content violations detected on devices. Stores hashes, not raw content.';
COMMENT ON TABLE audit_log IS 'Immutable record of all admin actions. Append-only.';
COMMENT ON TABLE distress_signals IS 'Safety valve events. Admin NOT notified to prevent abuse.';
COMMENT ON TABLE device_commands IS 'Command queue for remote device control. FCM/APNs deliver pending commands.';

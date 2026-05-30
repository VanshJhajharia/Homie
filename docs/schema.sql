-- ResidentERP Production Database Schema
-- Optimized for PostgreSQL 15+

-- Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. SOCIETIES (Tenants)
CREATE TABLE societies (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL,
    address TEXT,
    city VARCHAR(100),
    state VARCHAR(100),
    pincode VARCHAR(10),
    subscription_plan VARCHAR(50) DEFAULT 'basic',
    settings JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. TOWERS & UNITS
CREATE TABLE towers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id) ON DELETE CASCADE,
    name VARCHAR(50) NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE units (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tower_id UUID REFERENCES towers(id) ON DELETE CASCADE,
    unit_number VARCHAR(20) NOT NULL,
    unit_type VARCHAR(20) DEFAULT 'residential', -- 'residential', 'commercial'
    occupancy_status VARCHAR(20) DEFAULT 'vacant', -- 'owner_occupied', 'tenant_occupied', 'vacant'
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. USERS & RBAC
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    phone VARCHAR(15) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE,
    full_name VARCHAR(255) NOT NULL,
    profile_picture_url TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE user_society_roles (
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    society_id UUID REFERENCES societies(id) ON DELETE CASCADE,
    role VARCHAR(50) NOT NULL, -- 'resident', 'committee_member', 'guard', 'admin'
    unit_id UUID REFERENCES units(id),
    PRIMARY KEY (user_id, society_id, role)
);

-- 4. VISITOR MANAGEMENT
CREATE TABLE visitors (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id),
    unit_id UUID REFERENCES units(id),
    name VARCHAR(255) NOT NULL,
    phone VARCHAR(15),
    visitor_type VARCHAR(50) NOT NULL, -- 'guest', 'delivery', 'cab', 'service'
    vehicle_number VARCHAR(20),
    entry_time TIMESTAMPTZ,
    exit_time TIMESTAMPTZ,
    status VARCHAR(20) DEFAULT 'pending', -- 'pending', 'approved', 'declined', 'entered', 'exited'
    purpose TEXT,
    invited_by UUID REFERENCES users(id),
    qr_code_token TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. FINANCIALS & PAYMENTS
CREATE TABLE invoices (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id),
    unit_id UUID REFERENCES units(id),
    invoice_number VARCHAR(50) UNIQUE NOT NULL,
    amount DECIMAL(12, 2) NOT NULL,
    due_date DATE NOT NULL,
    status VARCHAR(20) DEFAULT 'pending', -- 'pending', 'paid', 'overdue', 'cancelled'
    description TEXT,
    billing_period_start DATE,
    billing_period_end DATE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    invoice_id UUID REFERENCES invoices(id),
    amount DECIMAL(12, 2) NOT NULL,
    payment_method VARCHAR(50), -- 'upi', 'card', 'net_banking'
    gateway_transaction_id TEXT,
    status VARCHAR(20) DEFAULT 'pending', -- 'pending', 'success', 'failed'
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 6. HELPDESK
CREATE TABLE complaints (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id),
    unit_id UUID REFERENCES units(id),
    raised_by UUID REFERENCES users(id),
    category VARCHAR(50) NOT NULL, -- 'plumbing', 'electrical', 'security', etc.
    priority VARCHAR(10) DEFAULT 'medium', -- 'low', 'medium', 'high', 'emergency'
    title VARCHAR(255) NOT NULL,
    description TEXT,
    status VARCHAR(20) DEFAULT 'open', -- 'open', 'assigned', 'resolved', 'closed'
    assigned_to UUID REFERENCES users(id), -- Vendor or Maintenance staff
    media_urls TEXT[],
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 7. AMENITIES & BOOKINGS
CREATE TABLE amenities (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    capacity INT,
    status VARCHAR(20) DEFAULT 'active', -- 'active', 'under_maintenance', 'inactive'
    cost_per_hour DECIMAL(10, 2) DEFAULT 0.00,
    rules TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE amenity_bookings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    amenity_id UUID REFERENCES amenities(id) ON DELETE CASCADE,
    resident_id UUID REFERENCES users(id) ON DELETE CASCADE,
    unit_id UUID REFERENCES units(id) ON DELETE CASCADE,
    booking_start TIMESTAMPTZ NOT NULL,
    booking_end TIMESTAMPTZ NOT NULL,
    status VARCHAR(20) DEFAULT 'confirmed', -- 'confirmed', 'cancelled', 'pending'
    cost DECIMAL(10, 2) NOT NULL,
    transaction_id UUID REFERENCES transactions(id),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 8. STAFF & ATTENDANCE
CREATE TABLE staff_members (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id) ON DELETE CASCADE,
    full_name VARCHAR(255) NOT NULL,
    phone VARCHAR(15) NOT NULL,
    role VARCHAR(50) NOT NULL, -- 'plumber', 'electrician', 'gardener', 'security_guard', 'cleaner'
    status VARCHAR(20) DEFAULT 'active', -- 'active', 'suspended', 'inactive'
    vehicle_number VARCHAR(20),
    profile_picture_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE staff_attendance (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    staff_id UUID REFERENCES staff_members(id) ON DELETE CASCADE,
    check_in TIMESTAMPTZ DEFAULT NOW(),
    check_out TIMESTAMPTZ,
    verified_by_guard_id UUID REFERENCES users(id)
);

-- 9. EMERGENCY SYSTEM
CREATE TABLE emergency_alerts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id) ON DELETE CASCADE,
    raised_by UUID REFERENCES users(id) ON DELETE SET NULL,
    category VARCHAR(50) NOT NULL, -- 'fire', 'medical', 'security_breach', 'elevator_entrapment'
    message TEXT,
    status VARCHAR(20) DEFAULT 'active', -- 'active', 'acknowledged', 'resolved'
    location_details TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    resolved_at TIMESTAMPTZ
);

-- 10. WATCHLIST & BLACKLISTS
CREATE TABLE visitor_watchlist (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id) ON DELETE CASCADE,
    phone VARCHAR(15) NOT NULL,
    name VARCHAR(255) NOT NULL,
    reason TEXT NOT NULL,
    flag_type VARCHAR(20) DEFAULT 'watchlist', -- 'watchlist', 'blacklisted'
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 11. ASSETS & INVENTORY
CREATE TABLE assets (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    category VARCHAR(50) NOT NULL, -- 'dg_set', 'water_pump', 'cctv_camera', 'lift'
    serial_number VARCHAR(100),
    location TEXT,
    purchase_date DATE,
    warranty_expiry DATE,
    status VARCHAR(20) DEFAULT 'operational', -- 'operational', 'faulty', 'under_service', 'decommissioned'
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE inventory (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id) ON DELETE CASCADE,
    item_name VARCHAR(255) NOT NULL,
    quantity INT NOT NULL DEFAULT 0,
    threshold_quantity INT NOT NULL DEFAULT 5,
    unit_type VARCHAR(20) DEFAULT 'pieces', -- 'pieces', 'liters', 'meters'
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 12. AUDIT LOGS (Compliance & Security)
CREATE TABLE audit_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    society_id UUID REFERENCES societies(id) ON DELETE CASCADE,
    user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    action VARCHAR(100) NOT NULL, -- 'USER_CREATE', 'INVOICE_WAIVE', 'EMERGENCY_LOCKDOWN'
    entity_name VARCHAR(50) NOT NULL, -- 'users', 'invoices', 'visitor_watchlist'
    entity_id UUID,
    change_log JSONB,
    ip_address VARCHAR(45),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 13. INDICES FOR PERFORMANCE
CREATE INDEX idx_visitors_otp ON visitors(qr_code_token) WHERE qr_code_token IS NOT NULL;
CREATE INDEX idx_visitors_society_time ON visitors(society_id, entry_time DESC);
CREATE INDEX idx_invoices_unit ON invoices(unit_id, status);
CREATE INDEX idx_invoices_society_status ON invoices(society_id, status);
CREATE INDEX idx_complaints_society ON complaints(society_id, status);
CREATE INDEX idx_bookings_range ON amenity_bookings(amenity_id, booking_start, booking_end);
CREATE INDEX idx_staff_society ON staff_members(society_id, role);
CREATE INDEX idx_attendance_today ON staff_attendance(check_in) WHERE check_out IS NULL;
CREATE INDEX idx_emergency_active ON emergency_alerts(society_id, status) WHERE status != 'resolved';
CREATE INDEX idx_watchlist_phone ON visitor_watchlist(society_id, phone);
CREATE INDEX idx_audit_log_society ON audit_logs(society_id, created_at DESC);

# ResidentERP API Contracts

## Base URL: `https://api.residenterp.com/v1`

| Module | Method | Endpoint | Description | Auth Required |
|--------|--------|----------|-------------|---------------|
| **Auth** | POST | `/auth/login` | OTP-based resident login | No |
| **Visitors** | POST | `/visitors/pre-approve` | Generate guest QR pass | Resident |
| **Visitors** | GET | `/visitors/pending` | List pending approvals for resident | Resident |
| **Visitors** | PATCH | `/visitors/:id/status` | Approve/Decline visitor | Resident/Guard |
| **Payments** | GET | `/payments/dues` | Fetch outstanding invoices | Resident |
| **Payments** | POST | `/payments/checkout` | Initialize UPI/Card payment | Resident |
| **Helpdesk** | POST | `/complaints` | File a new complaint with media | Resident |
| **Admin** | GET | `/admin/analytics/collections` | Fetch revenue collection data | Admin |
| **Admin** | GET | `/admin/gate/live` | Real-time stream of visitor activity | Guard/Admin |

## Request/Response Examples

### 1. Pre-approve Visitor
**POST** `/visitors/pre-approve`
```json
{
  "name": "Jane Doe",
  "phone": "+919876543210",
  "visitor_type": "guest",
  "expected_at": "2024-05-25T14:00:00Z"
}
```
**Response (201)**
```json
{
  "id": "uuid-v4",
  "qr_code_token": "RES-ERP-7AD92",
  "expiry": "2024-05-25T23:59:59Z"
}
```

### 2. Live Gate WebSocket Event
**Event:** `visitor_arrival`
```json
{
  "visitor_id": "uuid-v4",
  "name": "Flipkart Delivery",
  "unit_number": "T7-1204",
  "timestamp": "2026-05-22T12:05:00Z",
  "waiting_since": "45s"
}
```

### 3. File a Helpdesk Complaint
**POST** `/complaints`
**Auth Role:** `resident`
```json
{
  "category": "elevator",
  "priority": "high",
  "title": "Elevator making grinding noise in T7",
  "description": "The left elevator is making loud grinding sounds between floors 10 and 12.",
  "attachments": ["data:image/jpeg;base64,..."]
}
```
**Response (201 Created)**
```json
{
  "id": "complaint-uuid-v4",
  "status": "open",
  "sla_limit_hours": 12,
  "assigned_team": "Maintenance Staff",
  "created_at": "2026-05-22T18:48:00Z"
}
```

### 4. Initialize Payment & Checkout (UPI / Cards)
**POST** `/payments/checkout`
**Auth Role:** `resident`
```json
{
  "invoice_id": "invoice-uuid-v4",
  "payment_method": "upi",
  "vpa": "anshmusic@okaxis"
}
```
**Response (200 OK)**
```json
{
  "transaction_id": "tx-uuid-v4",
  "intent_url": "upi://pay?pa=marvel@hdfcbank&pn=MarvelTowers&am=5400.00&tr=tx-uuid-v4",
  "qr_payload": "00020101021226500010...",
  "status": "pending_authorization"
}
```

### 5. Payment Gateway Webhook Reconciliation
**POST** `/payments/webhooks/upi`
**Auth Role:** `System / Payment Gateway Key`
```json
{
  "transaction_id": "tx-uuid-v4",
  "gateway_reference_id": "UPI987654321012",
  "amount": 5400.00,
  "status": "success",
  "timestamp": "2026-05-22T18:49:15Z",
  "signature": "sha256-hex-digest-of-payload-and-secret"
}
```
**Response (200 OK)**
```json
{
  "reconciled": true,
  "invoice_status": "paid",
  "receipt_url": "https://cdn.residenterp.com/receipts/2026/05/REC-9821.pdf"
}
```

### 6. Book Amenity Calendar Slot
**POST** `/amenities/bookings`
**Auth Role:** `resident`
```json
{
  "amenity_id": "amenity-uuid-v4",
  "booking_start": "2026-05-25T16:00:00Z",
  "booking_end": "2026-05-25T18:00:00Z"
}
```
**Response (201 Created)**
```json
{
  "booking_id": "booking-uuid-v4",
  "status": "confirmed",
  "total_fee": 300.00,
  "requires_payment": false
}
```

### 7. Trigger Emergency Alarm Broadcast
**POST** `/emergency/trigger`
**Auth Role:** `resident` | `guard` | `admin`
```json
{
  "category": "medical",
  "message": "Elderly patient collapsed in Flat T7-1204.",
  "location_details": "Floor 12, Tower 7"
}
```
**Response (201 Created)**
```json
{
  "alert_id": "alert-uuid-v4",
  "active": true,
  "broadcasted_recipients": 1450,
  "notified_responders": ["Main Gate Guard Room", "Society Nurse Room"]
}
```

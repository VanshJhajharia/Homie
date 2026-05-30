# ResidentERP System Architecture

## Technology Stack
- **Frontend (Resident Mobile-First)**: React Native / Next.js PWA (Optimized for low-end Android).
- **Frontend (Admin Dashboard)**: Next.js + Vanilla CSS (High-density ERP UI).
- **Backend**: NestJS (Node.js) with TypeScript.
- **Database**: PostgreSQL (Transactional), Redis (Caching/Sockets).
- **Communication**: REST API + WebSockets (Socket.io) for real-time approvals.
- **Infrastructure**: Docker, AWS/GCP, S3 for media storage.

## Architecture Diagram (C4 Model - Level 2)

```mermaid
graph TD
    subgraph "Client Layer"
        MA[Resident Mobile App]
        AD[Admin Web Dashboard]
        SG[Security Guard App]
    end

    subgraph "API Gateway / Load Balancer"
        NGINX[NGINX / Cloud Load Balancer]
    end

    subgraph "Application Layer (Micro-modular Monolith)"
        BE[NestJS Backend]
        AuthS[Auth & RBAC Service]
        VisitS[Visitor Management]
        PayS[Payment & Billing]
        NotifS[Notification Engine]
        ChatS[Realtime WebSocket Server]
    end

    subgraph "Data Layer"
        PG[(PostgreSQL)]
        RD[(Redis Cache / PubSub)]
        S3[(S3 Object Store)]
    end

    subgraph "Third Party Integrations"
        UPI[UPI Payment Gateway]
        SMS[SMS Gateway]
        FCM[Firebase Cloud Messaging]
    end

    MA --> NGINX
    AD --> NGINX
    SG --> NGINX
    NGINX --> BE
    BE --> AuthS
    BE --> VisitS
    BE --> PayS
    BE --> NotifS
    BE --> ChatS
    AuthS --> PG
    VisitS --> PG
    PayS --> PG
    PayS --> UPI
    NotifS --> FCM
    NotifS --> SMS
    BE --> RD
    BE --> S3
```

## Scaling & Data Strategy
1. **Multi-Tenant Sharding**: Tenant-based (`society_id`) partitioning. High-volume tables (visitors, transactions, audit logs) are partitioned on (`society_id`, `created_at`).
2. **Read Replicas & CQRS**: Direct read operations for reports and analytics dashboards route to replica servers, while transactional writes hit the master nodes.
3. **Queue Workers (BullMQ / Redis)**: Asynchronous task processor queue handles invoice batch runs, push messages, SMS dispatching, PDF receipts generation, and cron audits.
4. **Edge Caching**: CDN nodes for binary objects (resident photos, visitor vehicle captures, vendor documentation).

---

## Offline-First Architecture (Mobile Client Sync)

To operate efficiently under poor network conditions (e.g. underground parking, remote gates), the mobile/guard client maintains a local database (SQLite/WatermelonDB) that syncs bidirectionally with the server.

```mermaid
sequenceDiagram
    participant C as Mobile/Guard Client (SQLite)
    participant S as Sync Engine (Server API)
    participant DB as Main Database (PostgreSQL)

    Note over C: Client works offline.<br/>Changes written to Local Sync Queue.
    C->>S: POST /sync (Send local modifications + Last Pulled Timestamp)
    activate S
    S->>DB: Process incoming changes (upsert, conflict checks)
    S->>DB: Query server changes since client's Last Pulled Timestamp
    DB-->>S: Return server modifications
    S-->>C: Response (200 OK: Send Server Modifications + Sync Acknowledged)
    deactivate S
    Note over C: Apply server changes.<br/>Flush local sync queue.<br/>Update Last Pulled Timestamp.
```

### Sync Strategy:
- **Client Logs**: All offline modifications write to an `outbox` queue locally.
- **Conflict Resolution**: Client writes utilize standard Vector Clocks. In case of concurrent modifications, the server applies *Last-Write-Wins (LWW)* based on reliable client timestamps verified against NTP network sync.
- **Watchlist Local Cache**: The guard's terminal keeps a local offline watchlist of phone numbers and names, allowing immediate warnings for blacklisted visitors even when completely disconnected.

---

## Real-Time Gate State Machine (WebSocket)

Real-time visitor approvals are orchestrated by a persistent Socket.io connection. Below is the gate arrival state transition:

```mermaid
stateDiagram-v2
    [*] --> ArrivalAtGate: Guard inputs info / Scans QR
    ArrivalAtGate --> ResidentNotified: Server emits 'visitor_arrival' via WS
    ResidentNotified --> TimeoutFCMFallback: 30s passes with no Socket Ack
    TimeoutFCMFallback --> PushFCMTriggered: Trigger Push Notification via APNS/FCM
    
    ResidentNotified --> ResidentApproved: Resident taps Approve (Socket/App)
    PushFCMTriggered --> ResidentApproved: Resident taps Approve (Push Notification)
    ResidentNotified --> ResidentDeclined: Resident taps Decline / Deny Entry
    PushFCMTriggered --> ResidentDeclined: Resident taps Decline / Deny Entry

    ResidentApproved --> GateAccessGranted: Gate terminal prints pass / Opens barrier
    ResidentDeclined --> AccessDenied: Entry recorded as Refused
    
    GateAccessGranted --> InsidePremises: Guard checks vehicle in
    InsidePremises --> ExitGate: Exit checked out by Guard
    ExitGate --> [*]
```

- **Optimistic UI updates**: Immediate UI updates occur on resident action; the network request retries transparently in the background if connection drops.
- **Failover**: If the WS socket fails to handshake within 3 seconds, client falls back to SSE (Server-Sent Events) or REST polling every 10 seconds.

---

## Security Model & RBAC Matrix

The system enforces Tenant Isolation at the database level by binding the authenticated user's session JWT to a specific `society_id`. Multi-tenant middleware filters database records automatically.

### Role-Based Access Control (RBAC) Matrix

| Module / Action | Resident | Committee Member | Security Guard | System Accountant | Super Admin |
|:---|:---:|:---:|:---:|:---:|:---:|
| **Pre-approve Guest** | ✓ | ✓ | ✗ | ✗ | ✓ |
| **Verify Gate Pass** | ✗ | ✗ | ✓ | ✗ | ✓ |
| **Trigger Emergency Alert** | ✓ | ✓ | ✓ | ✗ | ✓ |
| **Initiate Payments** | ✓ | ✓ | ✗ | ✗ | ✗ |
| **Waive Invoice / Edit Dues** | ✗ | ✗ | ✗ | ✓ | ✓ |
| **Assign Helpdesk Technician** | ✗ | ✓ | ✗ | ✗ | ✓ |
| **Configure Gate policies** | ✗ | ✓ | ✗ | ✗ | ✓ |
| **View Financial Audits** | ✗ | ✓ | ✗ | ✓ | ✓ |
| **Modify Watchlist** | ✗ | ✓ | ✓ | ✗ | ✓ |
| **System Settings** | ✗ | ✗ | ✗ | ✗ | ✓ |

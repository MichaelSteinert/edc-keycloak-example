# EDC Connector with Keycloak Claims

This repository contains a minimal example deployment of a **Provider** and a **Consumer** EDC (Eclipse Dataspace Connector) instance, showcasing data transfer using OAuth2-based Identification with Keycloak. The example demonstrates how Connectors can dynamically use and enforce claims (e.g., `role`, `region`) mapped directly from Keycloak user attributes.

## How to run
To start the infrastructure on your local machine, run:
```bash
docker compose up -d
```

### Available Resources:
- **Provider EDC Management API**: [http://localhost:19193](http://localhost:19193)
- **Consumer EDC Management API**: [http://localhost:29193](http://localhost:29193)
- **Keycloak**: [http://localhost:8080](http://localhost:8080) (Credentials: `admin` / `admin`)

## Components

### Keycloak (OAuth2 Identity Provider)
In this setup, Keycloak acts as the central Trust Anchor for Machine-to-Machine (M2M) communication. We are using the **OAuth2 Client Credentials Flow**:
1. Neither the Provider nor the Consumer know each other's credentials. They only know their own client credentials.
2. The Consumer asks Keycloak for an Access Token. Keycloak verifies the credentials and issues a **JWT (JSON Web Token)**.
3. Crucially, Keycloak uses **Protocol Mappers** to read the Consumer's group/user attributes (`role: partner`, `region: EU`) and injects them as **Claims** directly into the JWT.
4. The Consumer presents this JWT to the Provider. The Provider verifies the token's cryptographic signature against Keycloak's public keys (JWKS endpoint) and then extracts the claims to evaluate them against the EDC Policies.

Keycloak is pre-configured with:
- **Clients**: `provider` and `consumer` (Service Accounts enabled).
- **Groups & Attributes**: Provide the `partner` and `EU` attributes.

### EDC (Provider & Consumer)
Both Connectors are configured to trust the local Keycloak instance. They dynamically map incoming Keycloak claims using the following environment variables:
- `EDC_OAUTH_CLAIMS_PARTICIPANT_ROLE: role`
- `EDC_OAUTH_CLAIMS_PARTICIPANT_REGION: region`

### PostgreSQL
A single PostgreSQL database is provisioned and configured to store the control-plane and data-plane states for both Connectors in separate schemas (`provider` and `consumer`).

### Initialization Script
An automatic init script container (`init-provider-data`) runs on startup and registers:
1. An **Asset** linked to a generic public API (`https://jsonplaceholder.typicode.com/todos/1`).
2. Multiple **Policies** requiring the claims `edc:role == partner` and `edc:region == EU`.
3. Corresponding **Contract Definitions** to bind the policies to the asset.

## Bruno Collection
A pre-configured Bruno collection is included in the `bruno-collection/` directory to help you interact with the EDC Management APIs:
- Discover the catalog as a consumer.
- Negotiate a contract using the mapped Keycloak claims.
- Start the data transfer.

## EDC Communication Visualization
```mermaid
sequenceDiagram
    participant Consumer
    participant Keycloak
    participant Provider

    Note over Consumer, Keycloak: 1. OAuth2 M2M Auth Flow
    Consumer->>Keycloak: Request Token (Client ID + Secret)
    Keycloak-->>Consumer: Returns JWT Token (with 'partner' & 'EU' claims)

    Note over Consumer, Provider: 2. Dataspace Flow
    Consumer->>Provider: Request Catalog (Bearer JWT)
    
    Note over Provider, Keycloak: 3. Token Validation (Happens Transparently)
    Provider->>Keycloak: Fetch Public Keys (JWKS) to verify JWT signature
    Keycloak-->>Provider: Returns Public Keys
    
    Provider-->>Consumer: Returns Catalog (Assets & Policies)

    Consumer->>Provider: Negotiate Contract (Bearer JWT)
    Note right of Provider: Evaluates Token Claims against Policy<br/>(role == partner AND region == EU)
    Provider-->>Consumer: Contract Agreement

    Consumer->>Provider: Start Transfer Process
    Provider-->>Consumer: Data (via HttpData-PULL)
```

## Implementation Details & Design Decisions

### 1. Identity & Claim Agnosticism (JWT vs. Verifiable Credentials)
The EDC Policy Engine evaluates incoming requests based on abstract **Claims** (like `role` or `region`). 
In this specific example, we use a Keycloak OAuth2 extension to parse these claims from a standard JWT token. However, the custom `PolicyExtension.java` that enforces the contract rules (`edc:role == partner`, `edc:region == EU`) is completely **agnostic to the underlying identity mechanism**.
If you later decide to migrate from Keycloak (OAuth2/JWT) to a Decentralized Identity framework (DCP) using Verifiable Credentials (VCs), the exact same Policy Extension, Assets, and Contract Definitions will continue to work without modification. The EDC runtime ensures that claims are abstracted and provided to the policy engine uniformly.

### 2. Custom DataPlane Proxy Server (`CustomProxyDataPlaneExtension`)
You might notice the `CustomProxyDataPlaneExtension.java` and `ProxyController.java` in the connector codebase. 
Historically, the EDC Connector provided a generic, built-in Data Plane Proxy out-of-the-box. However, because data routing, security, load balancing, and transformation requirements vary wildly between use cases in production, the core EDC project decided to no longer maintain a "one-size-fits-all" proxy server. 
Instead, implementers are encouraged to build their own proxy logic. This repository implements exactly that: a minimal, custom Data Plane Proxy extension that intercepts the HTTP-PULL requests from the Consumer, verifies the Data Plane Authorization Token, and routes the traffic to the actual backend API (in our case, `jsonplaceholder`).

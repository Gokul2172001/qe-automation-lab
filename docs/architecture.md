# Architecture

## Current (v0.0)

```mermaid
flowchart LR
  Dev[Me] --> Compose[docker compose]
  Compose --> PG[(Postgres + pgdata volume)]
  Compose --> N8N[n8n + n8ndata volume]
  N8N -. next .-> PG
```

Services get added here as they are introduced.
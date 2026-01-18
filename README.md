# Grafana Alloy Monitoring Stack

A complete monitoring solution using Grafana Alloy as the unified telemetry collector.

## What's Included

| Component | Purpose |
|-----------|---------|
| **Grafana Alloy** | Unified collector - scrapes metrics, collects logs, forwards everything |
| **Prometheus** | Metrics storage and PromQL query backend |
| **Loki** | Log aggregation and storage |
| **cAdvisor** | Container metrics exporter |
| **Grafana** | Visualization and alerting UI |

## Features

- ✅ **Docker container metrics** - CPU, memory, network, disk I/O
- ✅ **Host system metrics** - CPU, memory, disk, network (node_exporter built into Alloy)
- ✅ **Docker container logs** - Automatic discovery and collection
- ✅ **Systemd service logs** - Journal collection for host services
- ✅ **Host log files** - syslog, auth.log, kernel logs
- ✅ **Keycloak OAuth** - Pre-configured for your Keycloak instance
- ✅ **Pre-built dashboards** - Docker, Host, Logs

## Quick Start

### 1. Prerequisites

```bash
# Ensure Docker and Docker Compose are installed
docker --version
docker compose version

# Create the external network if it doesn't exist
docker network create caddy-network
```

### 2. Configure Environment

```bash
cd alloy-stack
cp .env.example .env

# Edit .env with your hostname
nano .env
```

### 3. Deploy

```bash
docker compose up -d
```

### 4. Access

| Service | URL | Notes |
|---------|-----|-------|
| Grafana | http://localhost:3000 | Or via your reverse proxy |
| Alloy UI | http://localhost:12345 | Debugging/status |
| Prometheus | http://localhost:9090 | Internal - typically not exposed |
| Loki | http://localhost:3100 | Internal - typically not exposed |

## Dashboards

Three dashboards are pre-provisioned:

1. **Docker Containers** - Container CPU, memory, network, resource table
2. **Host System Metrics** - Host CPU, memory, disk, network, filesystem table
3. **Logs Explorer** - Unified log viewer with filters for Docker, systemd, and host logs

## Adding Custom Service Logs

### For Systemd Services

Journal logs are automatically collected. Filter by `unit` label in Grafana:

```logql
{job="systemd", unit="nginx.service"}
```

### For Non-Docker Services with Log Files

Edit `config/alloy/config.alloy` and add paths to the `local.file_match "host_logs"` section:

```hcl
local.file_match "host_logs" {
  path_targets = [
    // Existing logs...
    {__path__ = "/var/log/host/syslog", job = "syslog", host = env("HOSTNAME")},
    
    // Add your custom logs:
    {__path__ = "/var/log/host/nginx/access.log", job = "nginx-access", host = env("HOSTNAME")},
    {__path__ = "/var/log/host/nginx/error.log", job = "nginx-error", host = env("HOSTNAME")},
    {__path__ = "/var/log/host/myapp/*.log", job = "myapp", host = env("HOSTNAME")},
  ]
}
```

Then restart Alloy:
```bash
docker compose restart alloy
```

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        Your Server                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   ┌─────────────┐      Metrics      ┌─────────────┐             │
│   │  cAdvisor   │ ────────────────► │             │             │
│   └─────────────┘                   │             │             │
│                                     │    Alloy    │             │
│   ┌─────────────┐      Metrics      │   (unified  │             │
│   │  Host /sys  │ ────────────────► │  collector) │             │
│   │  /proc      │                   │             │             │
│   └─────────────┘                   └──────┬──────┘             │
│                                            │                     │
│   ┌─────────────┐      Logs                │                     │
│   │   Docker    │ ────────────────►        │                     │
│   │   Logs      │                          │                     │
│   └─────────────┘                          │                     │
│                                            │                     │
│   ┌─────────────┐      Logs                │                     │
│   │  Journald   │ ────────────────►        │                     │
│   └─────────────┘                          │                     │
│                                            │                     │
│                    ┌───────────────────────┴───────────────────┐ │
│                    │                                           │ │
│                    ▼                                           ▼ │
│            ┌─────────────┐                              ┌──────────┐
│            │ Prometheus  │                              │   Loki   │
│            │  (metrics)  │                              │  (logs)  │
│            └──────┬──────┘                              └────┬─────┘
│                   │                                          │     │
│                   └────────────────┬─────────────────────────┘     │
│                                    │                               │
│                                    ▼                               │
│                            ┌─────────────┐                         │
│                            │   Grafana   │                         │
│                            │  (queries   │                         │
│                            │   & viz)    │                         │
│                            └─────────────┘                         │
│                                                                    │
└────────────────────────────────────────────────────────────────────┘
```

## Troubleshooting

### Check Alloy Status

```bash
# View Alloy logs
docker logs alloy -f

# Access Alloy's built-in UI
open http://localhost:12345
```

### Check Prometheus Targets

```bash
# View Prometheus targets
open http://localhost:9090/targets
```

### No Metrics Appearing

1. Check Alloy is running: `docker ps | grep alloy`
2. Check Alloy logs: `docker logs alloy`
3. Check Prometheus is receiving data: `docker logs prometheus`
4. Verify cAdvisor is running: `docker ps | grep cadvisor`

### No Logs Appearing

1. Check Loki health: `curl http://localhost:3100/ready`
2. Check Alloy logs for Loki errors: `docker logs alloy | grep loki`
3. Verify Docker socket is mounted: `docker exec alloy ls -la /var/run/docker.sock`

### Journald Logs Not Working

The container needs access to:
- `/var/log/journal`
- `/run/log/journal`  
- `/etc/machine-id`

Verify mounts:
```bash
docker exec alloy ls -la /var/log/journal
```

## Reverse Proxy Configuration

### For Caddy

```caddyfile
grafana.yourdomain.com {
    reverse_proxy grafana:3000
}
```

### For Traefik

Add labels to the Grafana service in docker-compose.yml:
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.grafana.rule=Host(`grafana.yourdomain.com`)"
  - "traefik.http.services.grafana.loadbalancer.server.port=3000"
```

## Keycloak OAuth

OAuth is pre-configured in `config/grafana/grafana.ini` for your Keycloak at `portal.bkan0n.com`.

To change roles, create these roles in Keycloak:
- `grafana-admin` → Grafana Admin
- `grafana-editor` → Grafana Editor
- No role → Grafana Viewer

## Maintenance

### Backup

```bash
# Stop services
docker compose down

# Backup volumes
docker run --rm -v prometheus-data:/data -v $(pwd):/backup alpine tar czf /backup/prometheus-backup.tar.gz /data
docker run --rm -v loki-data:/data -v $(pwd):/backup alpine tar czf /backup/loki-backup.tar.gz /data
docker run --rm -v grafana-data:/data -v $(pwd):/backup alpine tar czf /backup/grafana-backup.tar.gz /data

# Start services
docker compose up -d
```

### Update Images

```bash
docker compose pull
docker compose up -d
```

### Clean Up Old Data

Prometheus retention is set to 30 days in docker-compose.yml.
Loki retention is set to 31 days in loki-config.yml.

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

## Deployment

A push to `main` runs `.github/workflows/deploy.yml`, which builds the images and starts the stack on the server over a remote Docker context. The server needs no checkout, compose file or `.env`. Pull requests only run the checks.

### 1. Settings

The stack's settings live in the 1Password Environment `vps-monitoring-prod` and are loaded at deploy time:

| Name | Purpose |
|------|---------|
| `HOSTNAME` | Label for host metrics and logs. Changing it makes the server show up as a new host |
| `GRAFANA_ADMIN_PASSWORD` | Used only the first time Grafana starts with an empty data volume |

GitHub Actions needs these to reach 1Password and the server:

| Name | Kind | Purpose |
|------|------|---------|
| `OP_SERVICE_ACCOUNT_TOKEN` | Secret | 1Password service account that can read only that Environment |
| `OP_ENVIRONMENT_ID` | Secret or variable | The Environment's ID, not its name |
| `SERVER_HOST_SSH_PRIVATE_KEY`, `SERVER_HOST_IP`, `SERVER_HOST_USER` | Secrets | SSH access to the server |

### 2. What must already exist on the server

The network and the data volumes are external, so a deploy never creates or deletes them. On a new server, create them once:

```bash
docker network create caddy-network
for v in alloy loki prometheus grafana; do docker volume create "$v-data"; done
```

### 3. Change config

Config files and dashboards are copied into the images by the `Dockerfile`. Edit them here and merge to `main`. Grafana saves dashboard edits made in its UI to its own database, so export those back to `dashboards/` to keep them.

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

Then merge to `main` to deploy it.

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
docker stop grafana alloy prometheus loki

# Backup volumes
docker run --rm -v prometheus-data:/data -v $(pwd):/backup alpine tar czf /backup/prometheus-backup.tar.gz /data
docker run --rm -v loki-data:/data -v $(pwd):/backup alpine tar czf /backup/loki-backup.tar.gz /data
docker run --rm -v grafana-data:/data -v $(pwd):/backup alpine tar czf /backup/grafana-backup.tar.gz /data

# Start services
docker start loki prometheus alloy grafana
```

### Update Images

Change the version and digest in the `Dockerfile` (and the cAdvisor tag in `docker-compose.yml`), then merge to `main`.

### Clean Up Old Data

Prometheus retention is set to 30 days in docker-compose.yml.
Loki retention is set to 31 days in loki-config.yml.

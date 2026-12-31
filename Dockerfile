# Config is baked into the images because the stack is deployed over a remote
# Docker context: files next to docker-compose.yml don't exist on the server.
#
# Base images are pinned to the versions the server already runs. Building from
# :latest would upgrade them on the next deploy.

FROM grafana/alloy:v1.12.1@sha256:c311595156fca7b1131683d383dae1acfd29e8879d347161d2a6f714ebac0c0b AS alloy
COPY config/alloy/config.alloy /etc/alloy/config.alloy

FROM grafana/loki:3.1.2@sha256:ae0d78305c9c06512dfdee24b518eee82716269707c5e02ce62462c415a2f0c2 AS loki
COPY config/loki/loki-config.yml /etc/loki/loki-config.yml

FROM prom/prometheus:v3.3.0@sha256:339ce86a59413be18d0e445472891d022725b4803fab609069110205e79fb2f1 AS prometheus
COPY config/prometheus/prometheus.yml /etc/prometheus/prometheus.yml

FROM grafana/grafana:11.4.0@sha256:d8ea37798ccc41061a62ab080f2676dda6bf7815558499f901bdb0f533a456fb AS grafana
COPY config/grafana/grafana.ini /etc/grafana/grafana.ini
COPY config/grafana/provisioning /etc/grafana/provisioning
# Not under /var/lib/grafana: the grafana-data volume is mounted there and would hide them.
COPY dashboards /etc/grafana/dashboards

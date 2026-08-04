# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository purpose

This is a personal homelab collection of Docker Compose stack definitions, deployed via Portainer CE. Each top-level directory is one independent stack containing a single `docker-compose.yml`. There is no application code, build system, test suite, or linter — changes are made directly to compose files and deployed through Portainer (or `docker compose up -d` on the host).

## Architecture

**Deployment model**: Portainer CE (`portainer/`) is the control plane, managing all other stacks. It talks to Docker not via the raw `/var/run/docker.sock`, but through `docker-socket-proxy/` (`lscr.io/linuxserver/socket-proxy`), which exposes a restricted subset of the Docker API over TCP on port 2375. Any stack that needs Docker API access (Portainer, `beszel`, `homepage`, `portracker`) connects to `docker-socket-proxy:2375` rather than mounting the socket directly.

**Shared network**: Stacks that need to reach the socket proxy join an external Docker network named `docker-socket-access`. This network is created once manually (`docker network create docker-socket-access`) and declared `external: true` in each stack's compose file — it is *not* created by any single compose file except `docker-socket-proxy/docker-compose.yml`, which owns it (`driver: bridge`, no `external`). When adding a new stack that needs Docker API visibility, join this same network and set `DOCKER_HOST: tcp://docker-socket-proxy:2375` rather than mounting the socket.

**Reverse proxy / TLS**: `nginx-proxy-manager/` fronts services at `*.vishalr.in` subdomains and stores its own state in MySQL (see below), not SQLite.

**Shared databases**: Some stacks depend on the `mysql/` stack's server at a fixed LAN IP (`192.168.0.249:3306`) rather than a container-network hostname — e.g. `nginx-proxy-manager` and `speedtest`. This means those stacks assume MySQL is reachable at that host IP, not merely "the mysql container is running." `postgresql/` and `mysql/` also each run a companion DB admin UI (`adminer`, `phpmyadmin`) as a second service in the same compose file.

**Homepage dashboard integration**: Most stacks carry `homepage.*` Docker labels (`homepage.group`, `homepage.name`, `homepage.icon`, `homepage.href`, `homepage.description`) consumed by the `homepage/` dashboard (`gethomepage/homepage`), which discovers them via the socket proxy. When adding a new service intended to appear on the dashboard, add matching labels following the existing `homepage.group` categories: Databases, Monitoring, Utilities, Artificial Intelligence, Docker.

**Stack independence**: Aside from the shared network and shared MySQL/Postgres servers noted above, stacks are otherwise self-contained — each declares its own named volumes and does not reference other stacks' volumes.

## Working with this repo

- There are no build, lint, or test commands — validate changes by checking compose file syntax (e.g. `docker compose -f <stack>/docker-compose.yml config`) and, where possible, actually deploying.
- Container ports are hand-assigned per stack to avoid host collisions (e.g. `phpmyadmin` on 8080, `omni-tools` on 7080, `stirling-pdf` on 7880). When adding a new service, check existing compose files for the port before picking one.
- Compose files in this repo contain plaintext credentials (DB passwords, app keys) directly in `environment:` blocks. Follow this existing convention for consistency, but flag to the user if you notice a credential that looks like it should be rotated or moved to a secret store — do not invent a secrets-management migration unprompted.

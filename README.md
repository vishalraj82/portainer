# My portainer stack

I love to self-host services. And what better than using a docker containers for spawning up the services.

This gives me the opportunity to learn and understand how things work. Plus all of my data never leaves my home  network.

So I have to worry about privacy or data leaks.


### Running the docker containers.

I am software engineer and heart, the one who loves and lives CLI (command line interface). But sometimes having a GUI is also fun.

Like I mentioned earlier, I rely primarily on docker to spawn up services. 


##  What services do I run

I host services which I categorize as
- Databases
- Monitoring
- Utilities
- Artificial Intelligence

### Pre-requsites

I like to use [Portainer CE](https://docs.portainer.io/start/install-ce) as my primary goto handler for docker stacks. It provides a convenient UI for managing all aspects of docker such as stacks, container, networks, volumes, images etc. It also allows creating edge nodes and edge groups. So basically if you run docker on multiple physical (or virtual) nodes, they can be added as edge nodes, which I think is very cool. Portainer, underneath, needs access to the docker socket proxy. While the docker socket `/var/lib/docker.sock` can be mounted as readonly volume inside the Portainer container, I like to run `lscr.io/linuxserver/socket-proxy:latest` because it provides fine grain control over what can be accessed using the docker socket. Hence, on the base machine, I start the two containers manually, from the CLI

- [lscr.io/linuxserver/socket-proxy:latest](https://docs.linuxserver.io/images/docker-socket-proxy/)
- [portainer/portainer-ce:latest](https://docs.portainer.io/start/install-ce/server/docker/linux)

I also create a docker network beforehand and use the reference wherever required (as we will later).

```
# Creating an external docker network

docker network create docker-socket-access
```

## Services hosted

- ### [*Docker socket proxy*](https://hub.docker.com/r/linuxserver/socket-proxy)
This create a wrapper around the actual docker socket file and allows fine grain control over the capabilities exposed when other container want to mount the docker proxy socket.

- ### [*Portainer*](https://hub.docker.com/r/portainer/portainer-ce)
This provides a browser based GUI to manage docker images, containers, volumes, networks and much more.
- ### [*Adguard*](https://hub.docker.com/r/adguard/adguardhome)
Provides network wide ad blocking capabilties. Additionally it can be used for other services such as DHCP for local network, local DNS management etc.
- ### [*Bento PDF*](https://github.com/alam00000/bentopdf-simple/pkgs/container/bentopdf-simple)
Provides a comprehensive tools to work with PDF files.
- ### [*Beszel*](https://hub.docker.com/r/henrygd/beszel)
Simple system monitoring system. When connected with docker socket, it can pull docker container as well.
- ### [*Homepage*](https://github.com/gethomepage/homepage/pkgs/container/homepage)
Allows to map services (local or otherwise) based on categories and other grouping capabilities. Highly custumizable.
- ### [*MySQL*](https://hub.docker.com/_/mysql)
Relational database server, bundled with [PHPMyAdmin](https://hub.docker.com/r/phpmyadmin/phpmyadmin) for a browser based admin UI.
- ### [*Nginx Proxy Manager*](https://hub.docker.com/r/jc21/nginx-proxy-manager)
Reverse proxy with a GUI for managing hosts, SSL certificates (Let's Encrypt) and access lists. Issuing SSL certificates requires a real domain with DNS you control; if you don't own one, a free DNS provider such as [DuckDNS](https://www.duckdns.org/) can be used instead.
- ### [*Ollama*](https://hub.docker.com/r/ollama/ollama) and [*Open WebUI*](https://github.com/open-webui/open-webui/pkgs/container/open-webui)
Runs large language models locally, with Open WebUI providing a ChatGPT-like browser interface on top.
- ### [*Omni tools*](https://hub.docker.com/r/iib0011/omni-tools)
A collection of everyday utility tools (conversion, text, image, etc.) in a single self-hosted app.
- ### [*Portracker*](https://hub.docker.com/r/mostafawahied/portracker)
Scans running containers and hosts to keep track of which ports are in use across the network.
- ### [*PostgreSQL*](https://hub.docker.com/_/postgres)
Relational database server, bundled with [Adminer](https://hub.docker.com/_/adminer) for a lightweight browser based admin UI.
- ### [*Speed test*](https://hub.docker.com/r/linuxserver/speedtest-tracker)
Periodically tests and tracks internet speed (ISP) over time, storing results in MySQL.
- ### [*Stirling PDF*](https://hub.docker.com/r/stirlingtools/stirling-pdf)
A comprehensive, locally hosted suite of tools for manipulating PDF files.

## Bootstrap order

Since Portainer itself is one of the stacks it manages, the first two containers have to be spawned by hand, in order, from the CLI:

1. **Docker socket proxy** — must be running first, since Portainer depends on it to talk to the Docker API.
   ```
   cd docker-socket-proxy
   docker compose up -d
   ```
2. **Portainer** — spawned next, also from the CLI.
   ```
   cd portainer
   docker compose up -d
   ```

Once Portainer is up, everything else is managed through its browser GUI — every other stack in this repo can be deployed from there instead of the CLI.

3. **MySQL** — deployed next, through the Portainer GUI. It is used as the database for Nginx Proxy Manager, so it must be up and reachable before that stack is deployed.
4. **Nginx Proxy Manager** — deployed after MySQL, and configured to use it as its database instead of the default SQLite.

   Nginx Proxy Manager needs a domain to issue SSL certificates (via Let's Encrypt) for all the local services. A real, owned domain is always the better option, but a free DNS provider such as [DuckDNS](https://www.duckdns.org/) works as an alternative if you don't have one.

### Or, start everything with one script

If you'd rather not go through Portainer at all — or just want every stack up in one go — run `./start-all.sh` from the repo root instead of following the manual steps above.

What it does:
- Runs `docker compose up -d` inside every stack directory, one at a time, in the same fixed dependency order described above (`docker-socket-proxy` first since `beszel`, `homepage`, `portracker` and `portainer` all attach to the network it creates; `mysql` before `nginx-proxy-manager`; everything else after).
- Stops immediately if any stack fails to start, instead of carrying on and starting stacks whose dependencies didn't come up.
- Prints which stack it's starting as it goes, and a summary of everything it started at the end.
- Warns (without blocking) if `docker-socket-proxy` is left out while something that needs it — `beszel`, `homepage`, `portracker`, or `portainer` — is still selected.
- Does not create a `.env` file or touch any `docker-compose.yml` — it only orchestrates the existing files.

Options:

| Option | Description |
| --- | --- |
| `--no-portainer` | Skip the Portainer stack. Shorthand for `--skip portainer`. |
| `--skip <name>[,<name>...]` | Comma-separated list of stacks to exclude. Repeatable. |
| `--only <name>[,<name>...]` | Comma-separated list of stacks to run exclusively (still in dependency order). Repeatable. |
| `-h`, `--help` | Show usage and the full list of valid stack names. |

`--skip` and `--only` are mutually exclusive, and both reject unknown stack names to catch typos.

Examples:

```
./start-all.sh
./start-all.sh --no-portainer
./start-all.sh --skip adguard,ollama-open-webui
./start-all.sh --skip mysql,nginx-proxy-manager --no-portainer
./start-all.sh --only mysql,nginx-proxy-manager
```
# Remote Dev Container (VS Code Tunnel + Antigravity CLI)

A lightweight, multi-architecture (`amd64` / `arm64`) Ubuntu 24.04 development container preconfigured with the official **VS Code CLI** (`code tunnel`), **Antigravity CLI** (`agy`), and **tmux** as the default integrated terminal in VS Code.

## Features

- **Multi-stage BuildKit image** based on `ubuntu:24.04` with APT cache mounts and `COPY --link` for fast rebuilds.
- **No exposed inbound ports:** Uses outbound VS Code Remote Tunnels via `code tunnel` instead of exposing SSH or HTTP ports.
- **Antigravity CLI (`agy`) preinstalled** in `/usr/local/bin/agy`.
- **Persistent `tmux` terminal by default:** On first boot, seeds VS Code Machine settings so new terminals attach to a persistent `main` tmux session (`tmux new-session -A -s main`), while keeping automated tasks and debuggers on `/bin/bash`.
- **Root runtime with graceful shutdown:** Runs as `root` in `/root/workspace` under `tini`, trapping `SIGTERM`/`SIGINT` to stop and unregister the tunnel cleanly.

## Repository Layout

| File | Purpose |
| --- | --- |
| `Dockerfile` | Multi-stage build (`base`, `vscode-cli`, `agy-cli`, `runtime`). |
| `entrypoint.sh` | Configures Git identity, marks `/root/workspace` safe for Git, seeds default VS Code `tmux` settings on first boot, starts `code tunnel`, and unregisters on exit. |
| `.dockerignore` | Strict allowlist (`*` + `!entrypoint.sh`) to keep the build context minimal. |

## Run with Docker Compose

Create a `compose.yaml` in your project directory:

```yaml
services:
  ubuntu:
    image: ghcr.io/fredikaputra/devbox:main
    container_name: ${COMPOSE_PROJECT_NAME:?set COMPOSE_PROJECT_NAME}
    hostname: ubuntu
    restart: always
    stop_grace_period: 30s
    environment:
      - TUNNEL_NAME=${COMPOSE_PROJECT_NAME:?set COMPOSE_PROJECT_NAME}
      # - GIT_USER_NAME=Your Name
      # - GIT_USER_EMAIL=you@example.com
      # - GEMINI_API_KEY=your-api-key
    volumes:
      - ./workspace:/root/workspace
      - ./gemini:/root/.gemini
      - ./vscode:/root/.vscode
      - ./vscode-server:/root/.vscode-server
```

Set `COMPOSE_PROJECT_NAME` in a `.env` file alongside `compose.yaml` and start the container:

```bash
echo "COMPOSE_PROJECT_NAME=my-devbox" > .env
docker compose up -d
```

To stop and cleanly unregister the tunnel:

```bash
docker compose down
```

### Environment Variables

| Variable | Required | Description |
| --- | --- | --- |
| `COMPOSE_PROJECT_NAME` | Yes (Compose) | Used by `compose.yaml` for both `container_name` and `TUNNEL_NAME`. |
| `TUNNEL_NAME` | No | Machine name passed to `code tunnel --name`. |
| `GIT_USER_NAME` | No | Sets `git config --global user.name` on startup. |
| `GIT_USER_EMAIL` | No | Sets `git config --global user.email` on startup. |
| `GEMINI_API_KEY` | No | Optional API key for headless Antigravity CLI usage instead of interactive sign-in. |

Any arguments set under `command:` in `compose.yaml` are forwarded directly to `code tunnel`.

## Connecting & First-Time Setup

### 1. Authorize VS Code Remote Tunnel

Check the container logs for the GitHub device login link and code:

```bash
docker compose logs -f
```

Complete the device authorization in your browser, then connect using either:
- **Browser:** Open the `vscode.dev/tunnel/...` URL printed in the logs.
- **VS Code Desktop:** Install the **Remote - Tunnels** extension and run **Remote-Tunnels: Connect to Tunnel...**.

### 2. Authenticate Antigravity CLI (`agy`)

Open a terminal inside VS Code and sign in using the headless flow:

```bash
agy login --no-browser
```

Open the printed authorization URL in your local browser, paste the resulting code back into the terminal, and start the CLI with:

```bash
agy
```

*(Alternatively, set `GEMINI_API_KEY` in `compose.yaml` to authenticate without a browser login.)*

## Build Locally

Build with Docker BuildKit enabled:

```bash
docker build -t ghcr.io/fredikaputra/devbox:main .
```

### Build Arguments

| Arg | Default | Description |
| --- | --- | --- |
| `VSCODE_COMMIT` | `""` | Pin a specific VS Code CLI commit SHA instead of `latest`. |
| `VSCODE_CACHEBUST` | `""` | Change this value to force re-downloading the VS Code CLI stage. |
| `AGY_CACHEBUST` | `""` | Change this value to force re-downloading the Antigravity CLI stage. |
| `GIT_USER_NAME` | `""` | Registers default Git `user.name` in `/etc/gitconfig` (`git config --system`); overridable at runtime via `compose.yaml` or `-e` (`--global`). |
| `GIT_USER_EMAIL` | `""` | Registers default Git `user.email` in `/etc/gitconfig` (`git config --system`); overridable at runtime via `compose.yaml` or `-e` (`--global`). |

Example forcing fresh CLI downloads:

```bash
docker build \
  --build-arg VSCODE_CACHEBUST="$(date +%s)" \
  --build-arg AGY_CACHEBUST="$(date +%s)" \
  -t ghcr.io/fredikaputra/devbox:main .
```

## Notes

- **Graceful shutdown:** `stop_grace_period: 30s` gives `entrypoint.sh` enough time to stop `code tunnel` and run `code tunnel unregister` on `docker compose down`.
- **Existing VS Code directories:** `entrypoint.sh` only creates `/root/.vscode-server/data/Machine/settings.json` when the file does not already exist. If `./vscode-server` already contains a `settings.json`, the script will leave it untouched and you will need to merge the `tmux` profile manually.
- **Installed runtime packages:** `ca-certificates`, `curl`, `git`, `libatomic1`, `openssh-client`, `procps`, `tini`, and `tmux`.
- **Docker-in-Docker:** Not included; this container is intended as an isolated dev workspace, so image builds are run on the host.
# syntax=docker/dockerfile:1
FROM ubuntu:latest

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ARG DEBIAN_FRONTEND=noninteractive
ARG TARGETARCH
ARG GIT_USER_NAME
ARG GIT_USER_EMAIL

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        git

RUN case "${TARGETARCH:-$(uname -m)}" in \
        amd64|x86_64)  CLI_OS="cli-alpine-x64" ;; \
        arm64|aarch64) CLI_OS="cli-alpine-arm64" ;; \
        *) echo "Unsupported architecture: ${TARGETARCH:-$(uname -m)}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://code.visualstudio.com/sha/download?build=stable&os=${CLI_OS}" | tar -xz -C /usr/local/bin; \
    chmod +x /usr/local/bin/code

RUN curl -fsSL https://antigravity.google/cli/install.sh | bash -s -- -d /usr/local/bin && \
    rm -rf /root/.cache

COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh

RUN if [[ -n "${GIT_USER_NAME:-}" ]]; then git config --global user.name "${GIT_USER_NAME}"; fi; \
    if [[ -n "${GIT_USER_EMAIL:-}" ]]; then git config --global user.email "${GIT_USER_EMAIL}"; fi

WORKDIR /workspace

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

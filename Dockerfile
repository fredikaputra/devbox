# syntax=docker/dockerfile:1

FROM ubuntu:latest AS base

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ARG DEBIAN_FRONTEND=noninteractive
ARG TARGETARCH

ENV LANG=C.UTF-8

RUN --mount=type=cache,id=apt-cache-${TARGETARCH},target=/var/cache/apt,sharing=locked \
    --mount=type=cache,id=apt-lists-${TARGETARCH},target=/var/lib/apt/lists,sharing=locked \
    rm -f /etc/apt/apt.conf.d/docker-clean && \
    echo 'Binary::apt::APT::Keep-Downloaded-Packages "true";' > /etc/apt/apt.conf.d/keep-cache && \
    apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl

FROM base AS vscode-cli

ARG TARGETARCH
ARG VSCODE_COMMIT=""
ARG VSCODE_CACHEBUST=""

RUN : "${VSCODE_CACHEBUST}"; \
    case "${TARGETARCH:-$(uname -m)}" in \
        amd64|x86_64)  CLI_OS="cli-linux-x64" ;; \
        arm64|aarch64) CLI_OS="cli-linux-arm64" ;; \
        *) echo "Unsupported architecture: ${TARGETARCH:-$(uname -m)}" >&2; exit 1 ;; \
    esac; \
    if [[ -n "${VSCODE_COMMIT}" ]]; then \
        VSCODE_URL="https://update.code.visualstudio.com/commit:${VSCODE_COMMIT}/${CLI_OS}/stable"; \
    else \
        VSCODE_URL="https://update.code.visualstudio.com/latest/${CLI_OS}/stable"; \
    fi; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors -o "${tmp}/vscode.tar.gz" "${VSCODE_URL}"; \
    tar -xzf "${tmp}/vscode.tar.gz" -C "${tmp}" code; \
    install -m 0755 "${tmp}/code" /usr/local/bin/code; \
    /usr/local/bin/code --version

FROM base AS agy-cli

ARG AGY_CACHEBUST=""

RUN : "${AGY_CACHEBUST}"; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors -o "${tmp}/install.sh" https://antigravity.google/cli/install.sh; \
    bash "${tmp}/install.sh" -d /usr/local/bin; \
    test -f /usr/local/bin/agy && ! test -L /usr/local/bin/agy; \
    /usr/local/bin/agy --version

FROM base AS laravel-cli

ARG LARAVEL_INSTALLER_CACHEBUST=""
ARG DEBIAN_FRONTEND=noninteractive
ARG TARGETARCH

RUN --mount=type=cache,id=apt-cache-${TARGETARCH},target=/var/cache/apt,sharing=locked \
    --mount=type=cache,id=apt-lists-${TARGETARCH},target=/var/lib/apt/lists,sharing=locked \
    apt-get update && apt-get install -y --no-install-recommends \
        xz-utils

RUN : "${LARAVEL_INSTALLER_CACHEBUST}"; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors -o "${tmp}/install.sh" https://laravel.com/install.sh; \
    LARAVEL_CLI_UNMANAGED_INSTALL=/usr/local/bin sh "${tmp}/install.sh"; \
    test -f /usr/local/bin/laravel && ! test -L /usr/local/bin/laravel && test -x /usr/local/bin/laravel; \
    /usr/local/bin/laravel --version; \
    help_out="$(/usr/local/bin/laravel new --help)"; \
    grep -q -- '--rust' <<< "${help_out}"

FROM base AS bun

ARG BUN_VERSION=""
ARG BUN_CACHEBUST=""
ARG DEBIAN_FRONTEND=noninteractive
ARG TARGETARCH

ENV BUN_INSTALL="/root/.bun"

RUN --mount=type=cache,id=apt-cache-${TARGETARCH},target=/var/cache/apt,sharing=locked \
    --mount=type=cache,id=apt-lists-${TARGETARCH},target=/var/lib/apt/lists,sharing=locked \
    apt-get update && apt-get install -y --no-install-recommends \
        unzip

RUN : "${BUN_CACHEBUST}"; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors -o "${tmp}/install.sh" https://bun.sh/install; \
    if [[ -n "${BUN_VERSION}" ]]; then \
        bash "${tmp}/install.sh" "${BUN_VERSION}"; \
    else \
        bash "${tmp}/install.sh"; \
    fi; \
    ln -sfn bun "${BUN_INSTALL}/bin/bunx"; \
    test "$(readlink "${BUN_INSTALL}/bin/bunx")" = "bun"; \
    "${BUN_INSTALL}/bin/bun" --version; \
    "${BUN_INSTALL}/bin/bunx" --version

FROM base AS viteplus

ARG VITEPLUS_VERSION="latest"
ARG VITEPLUS_CACHEBUST=""

ENV VP_HOME="/root/.vite-plus"

RUN : "${VITEPLUS_CACHEBUST}"; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors -o "${tmp}/install.sh" https://vite.plus; \
    VP_HOME="${VP_HOME}" VP_VERSION="${VITEPLUS_VERSION}" VP_NODE_MANAGER="yes" bash "${tmp}/install.sh"; \
    test -x "${VP_HOME}/bin/vp"; \
    "${VP_HOME}/bin/vp" --version

FROM base AS rust

ARG RUST_TOOLCHAIN="stable"
ARG RUST_CACHEBUST=""

ENV RUSTUP_HOME="/root/.rustup" \
    CARGO_HOME="/root/.cargo"

RUN : "${RUST_CACHEBUST}"; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors -o "${tmp}/rustup-init.sh" https://sh.rustup.rs; \
    sh "${tmp}/rustup-init.sh" -y --no-modify-path --profile minimal --component rustfmt --component clippy --default-toolchain "${RUST_TOOLCHAIN}"; \
    "${CARGO_HOME}/bin/rustup" --version; \
    "${CARGO_HOME}/bin/rustc" --version; \
    "${CARGO_HOME}/bin/cargo" --version

FROM base AS playwright

# Temporarily pinned until pestphp/pest-plugin-browser fixes the Playwright 1.66+ stdin-EOF issue.
ARG PLAYWRIGHT_VERSION="1.65.2"
ARG PLAYWRIGHT_BROWSERS="chromium"
ARG PLAYWRIGHT_CACHEBUST=""

ENV PLAYWRIGHT_BROWSERS_PATH="/ms-playwright"

RUN --mount=type=bind,from=bun,source=/root/.bun,target=/tmp/bun \
    : "${PLAYWRIGHT_CACHEBUST}"; \
    read -ra browsers <<< "${PLAYWRIGHT_BROWSERS}"; \
    test "${#browsers[@]}" -gt 0; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    PATH="/tmp/bun/bin:${PATH}" TMPDIR="${tmp}" BUN_INSTALL_CACHE_DIR="${tmp}/bun-cache" \
        /tmp/bun/bin/bun x --bun "playwright@${PLAYWRIGHT_VERSION}" install "${browsers[@]}"; \
    test -d "${PLAYWRIGHT_BROWSERS_PATH}" && test -n "$(ls -A "${PLAYWRIGHT_BROWSERS_PATH}")"

FROM base AS s6-overlay

ARG S6_OVERLAY_VERSION="3.2.3.2"
ARG DEBIAN_FRONTEND=noninteractive
ARG TARGETARCH

RUN --mount=type=cache,id=apt-cache-${TARGETARCH},target=/var/cache/apt,sharing=locked \
    --mount=type=cache,id=apt-lists-${TARGETARCH},target=/var/lib/apt/lists,sharing=locked \
    apt-get update && apt-get install -y --no-install-recommends \
        xz-utils

RUN case "${TARGETARCH:-$(uname -m)}" in \
        amd64|x86_64)  S6_ARCH="x86_64" ;; \
        arm64|aarch64) S6_ARCH="aarch64" ;; \
        *) echo "Unsupported architecture: ${TARGETARCH:-$(uname -m)}" >&2; exit 1 ;; \
    esac; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    base_url="https://github.com/just-containers/s6-overlay/releases/download/v${S6_OVERLAY_VERSION}"; \
    for f in \
        "s6-overlay-noarch.tar.xz" \
        "s6-overlay-noarch.tar.xz.sha256" \
        "s6-overlay-${S6_ARCH}.tar.xz" \
        "s6-overlay-${S6_ARCH}.tar.xz.sha256"; do \
        curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors \
            -o "${tmp}/${f}" "${base_url}/${f}"; \
    done; \
    (cd "${tmp}" && sha256sum -c "s6-overlay-noarch.tar.xz.sha256" "s6-overlay-${S6_ARCH}.tar.xz.sha256"); \
    mkdir -p /opt/s6-overlay-rootfs; \
    tar -C /opt/s6-overlay-rootfs -Jxpf "${tmp}/s6-overlay-noarch.tar.xz"; \
    tar -C /opt/s6-overlay-rootfs -Jxpf "${tmp}/s6-overlay-${S6_ARCH}.tar.xz"; \
    test -x /opt/s6-overlay-rootfs/init; \
    test -d /opt/s6-overlay-rootfs/command; \
    test -d /opt/s6-overlay-rootfs/etc/s6-overlay/user-bundles.d/user/contents.d

FROM base AS rustfs

ARG RUSTFS_VERSION="1.1.0"
ARG RUSTFS_CLI_VERSION="0.1.40"
ARG RUSTFS_CACHEBUST=""
ARG DEBIAN_FRONTEND=noninteractive
ARG TARGETARCH

RUN --mount=type=cache,id=apt-cache-${TARGETARCH},target=/var/cache/apt,sharing=locked \
    --mount=type=cache,id=apt-lists-${TARGETARCH},target=/var/lib/apt/lists,sharing=locked \
    apt-get update && apt-get install -y --no-install-recommends \
        unzip

RUN : "${RUSTFS_CACHEBUST}"; \
    case "${TARGETARCH:-$(uname -m)}" in \
        amd64|x86_64)  RUSTFS_ARCH="x86_64";  RC_ARCH="amd64" ;; \
        arm64|aarch64) RUSTFS_ARCH="aarch64"; RC_ARCH="arm64" ;; \
        *) echo "Unsupported architecture: ${TARGETARCH:-$(uname -m)}" >&2; exit 1 ;; \
    esac; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    if [[ -n "${RUSTFS_VERSION}" ]]; then \
        rustfs_url="https://github.com/rustfs/rustfs/releases/download/${RUSTFS_VERSION}/rustfs-linux-${RUSTFS_ARCH}-gnu-v${RUSTFS_VERSION}.zip"; \
    else \
        rustfs_url="https://github.com/rustfs/rustfs/releases/latest/download/rustfs-linux-${RUSTFS_ARCH}-gnu-latest.zip"; \
    fi; \
    curl -fsSL --connect-timeout 15 --max-time 600 --retry 3 --retry-delay 2 --retry-all-errors \
        -o "${tmp}/rustfs.zip" "${rustfs_url}"; \
    unzip -q "${tmp}/rustfs.zip" rustfs -d "${tmp}"; \
    install -m 0755 "${tmp}/rustfs" /usr/local/bin/rustfs; \
    test -f /usr/local/bin/rustfs && ! test -L /usr/local/bin/rustfs && test -x /usr/local/bin/rustfs; \
    /usr/local/bin/rustfs --version; \
    rc_tar="rustfs-cli-linux-${RC_ARCH}-gnu-v${RUSTFS_CLI_VERSION}.tar.gz"; \
    rc_base="https://github.com/rustfs/cli/releases/download/v${RUSTFS_CLI_VERSION}"; \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors \
        -o "${tmp}/${rc_tar}" "${rc_base}/${rc_tar}"; \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors \
        -o "${tmp}/${rc_tar}.sha256" "${rc_base}/${rc_tar}.sha256"; \
    (cd "${tmp}" && sha256sum -c "${rc_tar}.sha256"); \
    tar -xzf "${tmp}/${rc_tar}" -C "${tmp}" rc; \
    install -m 0755 "${tmp}/rc" /usr/local/bin/rc; \
    test -f /usr/local/bin/rc && ! test -L /usr/local/bin/rc && test -x /usr/local/bin/rc; \
    /usr/local/bin/rc --version

FROM base AS runtime

ARG DEBIAN_FRONTEND=noninteractive
ARG TARGETARCH
ARG PHP_VERSION="8.5"
ARG MONGODB_VERSION="9.0"
ARG PLAYWRIGHT_VERSION="1.65.2"
ARG PLAYWRIGHT_BROWSERS="chromium"
ARG PLAYWRIGHT_CACHEBUST=""

RUN --mount=type=cache,id=apt-cache-${TARGETARCH},target=/var/cache/apt,sharing=locked \
    --mount=type=cache,id=apt-lists-${TARGETARCH},target=/var/lib/apt/lists,sharing=locked \
    tmp="$(mktemp -d)" && \
    trap 'rm -rf "${tmp}"' EXIT && \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors \
        -o "${tmp}/debsuryorg-archive-keyring.deb" \
        https://packages.sury.org/debsuryorg-archive-keyring.deb && \
    dpkg -i "${tmp}/debsuryorg-archive-keyring.deb" && \
    curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 --retry-all-errors \
        -o "/usr/share/keyrings/mongodb-server-${MONGODB_VERSION%%.*}.asc" \
        "https://pgp.mongodb.com/server-${MONGODB_VERSION%%.*}.asc" && \
    . /etc/os-release && \
    printf 'Types: deb\nURIs: https://packages.sury.org/php/\nSuites: %s\nComponents: main\nSigned-By: /usr/share/keyrings/debsuryorg-archive-keyring.gpg\n' \
        "${VERSION_CODENAME}" > /etc/apt/sources.list.d/php.sources && \
    printf 'Types: deb\nURIs: https://repo.mongodb.org/apt/ubuntu\nSuites: %s/mongodb-org/%s\nComponents: multiverse\nSigned-By: /usr/share/keyrings/mongodb-server-%s.asc\n' \
        "${VERSION_CODENAME}" "${MONGODB_VERSION}" "${MONGODB_VERSION%%.*}" > "/etc/apt/sources.list.d/mongodb-org-${MONGODB_VERSION}.sources" && \
    apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        git \
        libatomic1 \
        libssl-dev \
        mongodb-org \
        mysql-server \
        openssh-client \
        "php${PHP_VERSION}-bcmath" \
        "php${PHP_VERSION}-cli" \
        "php${PHP_VERSION}-curl" \
        "php${PHP_VERSION}-gd" \
        "php${PHP_VERSION}-intl" \
        "php${PHP_VERSION}-mbstring" \
        "php${PHP_VERSION}-mysql" \
        "php${PHP_VERSION}-pgsql" \
        "php${PHP_VERSION}-redis" \
        "php${PHP_VERSION}-sqlite3" \
        "php${PHP_VERSION}-xdebug" \
        "php${PHP_VERSION}-xml" \
        "php${PHP_VERSION}-zip" \
        pkg-config \
        postgresql \
        postgresql-client \
        procps \
        tmux \
        unzip \
        xz-utils && \
    test -d "/etc/php/${PHP_VERSION}/cli/conf.d" && \
    printf 'memory_limit = -1\nxdebug.mode = off\n' > "/etc/php/${PHP_VERSION}/cli/conf.d/99-devbox.ini" && \
    php -v && \
    test "$(php -r 'echo PHP_MAJOR_VERSION . "." . PHP_MINOR_VERSION;')" = "${PHP_VERSION}" && \
    test "$(php -r 'echo ini_get("memory_limit");')" = "-1" && \
    test "$(php -r 'echo implode(",", xdebug_info("mode"));')" = "" && \
    test "$(XDEBUG_MODE=coverage php -r 'echo implode(",", xdebug_info("mode"));')" = "coverage" && \
    mysqld --version && \
    psql --version && \
    mongod --version && \
    mongosh --version && \
    rm -rf /var/lib/mysql/* && \
    groupadd --system rustfs && \
    useradd --system --gid rustfs --home-dir /var/lib/rustfs --shell /usr/sbin/nologin rustfs && \
    install -d -o rustfs -g rustfs /var/lib/rustfs /var/log/rustfs && \
    install -d /root/workspace

RUN --mount=type=cache,id=apt-cache-${TARGETARCH},target=/var/cache/apt,sharing=locked \
    --mount=type=cache,id=apt-lists-${TARGETARCH},target=/var/lib/apt/lists,sharing=locked \
    --mount=type=bind,from=bun,source=/root/.bun,target=/tmp/bun \
    : "${PLAYWRIGHT_CACHEBUST}"; \
    read -ra browsers <<< "${PLAYWRIGHT_BROWSERS}"; \
    test "${#browsers[@]}" -gt 0; \
    tmp="$(mktemp -d)"; \
    trap 'rm -rf "${tmp}"' EXIT; \
    PATH="/tmp/bun/bin:${PATH}" TMPDIR="${tmp}" BUN_INSTALL_CACHE_DIR="${tmp}/bun-cache" \
        /tmp/bun/bin/bun x --bun "playwright@${PLAYWRIGHT_VERSION}" install-deps "${browsers[@]}"; \
    rm -f /etc/apt/apt.conf.d/keep-cache

COPY --link --from=s6-overlay /opt/s6-overlay-rootfs/ /
COPY --link --from=composer:2 /usr/bin/composer /usr/local/bin/composer
RUN composer -V

COPY --link --from=agy-cli /usr/local/bin/agy /usr/local/bin/agy
COPY --link --from=vscode-cli /usr/local/bin/code /usr/local/bin/code
COPY --link --from=laravel-cli /usr/local/bin/laravel /usr/local/bin/laravel
COPY --link --from=rustfs /usr/local/bin/rustfs /usr/local/bin/rustfs
COPY --link --from=rustfs /usr/local/bin/rc /usr/local/bin/rc
COPY --link --from=bun /root/.bun /root/.bun
COPY --link --from=viteplus /root/.vite-plus /root/.vite-plus
COPY --link --from=rust /root/.rustup /root/.rustup
COPY --link --from=rust /root/.cargo /root/.cargo
COPY --link --from=playwright /ms-playwright /ms-playwright
COPY --link tmux.conf /etc/tmux.conf
COPY --link s6-rc.d/ /etc/s6-overlay/s6-rc.d/
COPY --link user-bundles.d/user/contents.d/ /etc/s6-overlay/user-bundles.d/user/contents.d/

ENV BUN_INSTALL="/root/.bun" \
    VP_HOME="/root/.vite-plus" \
    RUSTUP_HOME="/root/.rustup" \
    CARGO_HOME="/root/.cargo" \
    COMPOSER_HOME="/root/.config/composer" \
    PLAYWRIGHT_BROWSERS_PATH="/ms-playwright" \
    S6_KILL_GRACETIME="25000" \
    S6_CMD_WAIT_FOR_SERVICES_MAXTIME="0" \
    PATH="/root/.bun/bin:/root/.cargo/bin:/root/.vite-plus/bin:${PATH}:/root/.config/composer/vendor/bin"

ARG GIT_USER_NAME=""
ARG GIT_USER_EMAIL=""
RUN if [[ -n "${GIT_USER_NAME}" ]]; then \
        git config --system user.name "${GIT_USER_NAME}"; \
    fi && \
    if [[ -n "${GIT_USER_EMAIL}" ]]; then \
        git config --system user.email "${GIT_USER_EMAIL}"; \
    fi

WORKDIR /root/workspace

ENTRYPOINT ["/init"]

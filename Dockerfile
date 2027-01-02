FROM node:24-bookworm-slim

RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        bubblewrap ca-certificates curl gh git openssh-client procps ripgrep vim \
        fontconfig fonts-liberation libasound2 libatk-bridge2.0-0 libgbm1 \
        libnss3 libxcomposite1 libxdamage1 libxfixes3 libxkbcommon0 libxrandr2 \
    && rm -rf /var/lib/apt/lists/*

# Install the server and its bundled web UI outside the persistent home directory.
RUN set -eu; \
    version=0.1.18; \
    case "$(dpkg --print-architecture)" in \
        amd64) arch=x64;   sha=f0e117ca1fd9319a6161db432f99db7f51ef26d59e1efdb5dd3001eab97f75b2 ;; \
        arm64) arch=arm64; sha=2ca70437fa3e5ab01db0c9f97a8d4a8e9cd5f774815522816536f1ba6ed09bb5 ;; \
        *) echo "Unsupported architecture" >&2; exit 1 ;; \
    esac; \
    curl -fsSL --retry 3 -o /tmp/t3.tar.gz \
        "https://github.com/pingdotgg/t3code/releases/download/v${version}/t3-${version}-linux-${arch}.tar.gz"; \
    echo "$sha  /tmp/t3.tar.gz" | sha256sum -c -; \
    mkdir /opt/t3; \
    tar -xzf /tmp/t3.tar.gz -C /opt/t3 --strip-components=1; \
    rm /tmp/t3.tar.gz; \
    printf '%s\n' '#!/bin/sh' 'exec /opt/t3/t3 "$@"' > /usr/local/bin/t3; \
    chmod 755 /usr/local/bin/t3

RUN npm install --global --no-audit --no-fund @openai/codex@0.180.0 \
    && rm -rf /root/.npm \
    && install -d -o node -g node /workspace

COPY --from=oven/bun:1.5.0-slim /usr/local/bin/bun /usr/local/bin/bun
RUN ln -s bun /usr/local/bin/bunx

USER node
ENV HOME=/home/node SHELL=/bin/bash
ENV PATH="${PATH}:${HOME}/.bun/bin"
WORKDIR /workspace
RUN t3 --version && codex --version && gh --version && bun --version && bunx --version

EXPOSE 3773
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD curl -fsS http://127.0.0.1:3773/.well-known/t3/environment > /dev/null || exit 1

# t3 serve prints a one-time token and QR code on stdout. Keep them out of Coolify logs.
CMD ["sh", "-c", "echo 'Run this in the container terminal with your own domain to pair a device'; echo 't3 auth pairing create --base-url https://t3.example.com --ttl 5m'; exec t3 serve --host 0.0.0.0 --port 3773 >/dev/null"]

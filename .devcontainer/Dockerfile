FROM mcr.microsoft.com/devcontainers/universal:2

USER root

# Pre-install cloudflared so restarts (including headless API wake) do not re-download it
RUN curl -fsSL "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64" -o /usr/local/bin/cloudflared \
    && chmod 755 /usr/local/bin/cloudflared

# OS-level entrypoint guarantees auto-start on EVERY container boot (even without VS Code attached)
COPY entrypoint.sh /usr/local/bin/fsb-entrypoint.sh
RUN chmod 755 /usr/local/bin/fsb-entrypoint.sh

USER codespace

ENTRYPOINT ["/usr/local/bin/fsb-entrypoint.sh"]
CMD []

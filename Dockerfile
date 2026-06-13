# Deploy Coder on Koyeb and other PaaS platforms that build from a root
# Dockerfile. This wraps the official image instead of compiling the monorepo
# from source, which buildpacks cannot do reliably.
FROM ghcr.io/coder/coder:latest

ENV CODER_TELEMETRY_INSTALL_SOURCE=koyeb

# Allow the platform run command to invoke /opt/coder directly.
ENTRYPOINT []

# EasyDeployDev Coder deployment image.
#
# Wraps the official Coder image for PaaS platforms such as Koyeb, Render, and
# Heroku. The monorepo cannot be compiled reliably with default Go buildpacks.
#
# Multi-arch images are published to GHCR on release tags. See
# deploy/koyeb/README.md and .github/workflows/docker-release.yml.

ARG CODER_BASE_VERSION=latest
FROM ghcr.io/coder/coder:${CODER_BASE_VERSION}

ARG VERSION=dev
ARG REVISION=unknown
ARG SOURCE=https://github.com/EasyDeployDev/coder

LABEL \
	org.opencontainers.image.title="Coder (EasyDeployDev)" \
	org.opencontainers.image.description="Self-hosted remote development platform deployment image" \
	org.opencontainers.image.url="https://github.com/EasyDeployDev/coder" \
	org.opencontainers.image.source="${SOURCE}" \
	org.opencontainers.image.version="${VERSION}" \
	org.opencontainers.image.revision="${REVISION}"

ENV CODER_TELEMETRY_INSTALL_SOURCE=easydeploydev

# Allow the platform run command to invoke /opt/coder directly.
ENTRYPOINT []

---
display_name: Trigger.dev
description: Clone and run the Trigger.dev monorepo in a Coder workspace for local platform development
icon: ../../../site/static/icon/nodejs.svg
maintainer_github: coder
verified: false
tags: [docker, nodejs, pnpm, typescript, monorepo, postgres, redis, trigger]
---

# Trigger.dev

Provision a Docker-based [Coder workspace](https://coder.com/docs/workspaces)
for the
[`triggerdotdev/trigger.dev`](https://github.com/triggerdotdev/trigger.dev)
monorepo.

This template is designed for local Trigger.dev platform development, following
the repository's contributor setup:

- build a workspace image with `docker build`, starting from
  `codercom/enterprise-node:ubuntu`
- clone the `trigger.dev` monorepo into the workspace home directory
- enable the pinned `pnpm` toolchain with Corepack
- create a local `.env` file with generated development secrets
- start the repo's Docker services for Postgres and Redis
- run database migrations
- build the core packages the webapp depends on
- start the Trigger.dev webapp on port `3030`

## Prerequisites

### Infrastructure

The VM you run Coder on must have a running Docker socket and the `coder` user
must be added to the Docker group:

```sh
# Add coder user to Docker group
sudo adduser coder docker

# Restart Coder server
sudo systemctl restart coder

# Test Docker
sudo -u coder docker ps
```

This template also runs the workspace container in privileged mode and keeps a
dedicated Docker data volume so Trigger.dev's local services can run inside the
workspace without competing with other workspaces. The workspace image is built
locally from the template's `Dockerfile` and includes `protobuf-compiler` up
front so first startup does less work.

## Workspace layout

The repository is cloned into:

```text
~/trigger.dev
```

A convenience symlink is also created at:

```text
~/project
```

The inner Docker daemon stores its data in a persistent workspace volume, so
images and containers survive workspace restarts.

## Apps

- **Trigger.dev Webapp** for the local dashboard on port `3030`
- **code-server** for editing the monorepo in the browser

## First startup

The first workspace start can take several minutes because it installs
dependencies, boots Docker services, runs migrations, and builds the packages
the webapp needs.

Startup logs are written to:

```text
/tmp/trigger-dev-services.log
/tmp/trigger-dev-migrate.log
/tmp/trigger-dev-build.log
/tmp/trigger-dev-webapp.log
```

## Notes

- The template generates local development secrets the first time it creates
  `.env`. Existing `.env` files are preserved.
- After the webapp is ready, sign in locally and create an org and project.
- For manual SDK and CLI testing, the upstream repo's
  `references/hello-world` project is available inside the cloned monorepo.

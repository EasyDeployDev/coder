---
display_name: nanodb-orm Todos
description: Clone and run the nanodb-orm-todos Bun and Next.js app in a Coder workspace
icon: ../../../site/static/icon/nodejs.svg
maintainer_github: coder
verified: false
tags: [bun, nextjs, typescript, sqlite, nanodb]
---

# nanodb-orm Todos

Provision a Docker-based [Coder workspace](https://coder.com/docs/workspaces)
for the
[`EasyDeployDev/nanodb-orm-todos`](https://github.com/EasyDeployDev/nanodb-orm-todos)
application.

The workspace automatically:

- clones the `nanodb-orm-todos` repository into the workspace home directory
- installs Bun and project dependencies
- starts the Next.js development server on port `3000`
- exposes a browser preview app and code-server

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

## Workspace layout

The repository is cloned into:

```text
~/nanodb-orm-todos
```

The application uses a local SQLite database inside the project:

```text
~/nanodb-orm-todos/data/todos.db
```

Because the workspace home directory is stored on a persistent Docker volume,
your Git checkout and local database survive workspace restarts.

## Apps

- **code-server** for editing the project in the browser
- **nanodb-orm Todos** for previewing the running app

## Notes

This template is intentionally repo-specific. If you want to adapt it for other
Bun or Next.js projects, update the Git repository URL and the startup script in
`main.tf`.

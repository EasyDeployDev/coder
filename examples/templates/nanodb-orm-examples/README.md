---
display_name: nanodb-orm Examples
description: Clone and explore the nanodb-orm-examples repository in a Coder workspace
icon: ../../../site/static/icon/nodejs.svg
maintainer_github: coder
verified: false
tags: [nodejs, typescript, nanodb, examples]
---

# nanodb-orm Examples

Provision a Docker-based [Coder workspace](https://coder.com/docs/workspaces)
for the
[`EasyDeployDev/nanodb-orm-examples`](https://github.com/EasyDeployDev/nanodb-orm-examples)
repository.

This template is designed for editing, exploring, and extending the examples
repo. It automatically:

- clones the `nanodb-orm-examples` repository into the workspace home directory
- lets you select a use-case folder to focus on
- installs dependencies inside the selected use-case when a `package.json`
  exists
- creates a `~/project` symlink that points at the selected use-case
- exposes code-server for browser-based editing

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
~/nanodb-orm-examples
```

For convenience, the selected use-case is linked at:

```text
~/project
```

## Use-case options

- `nextjs-elysia-auth-todos`
- `express-api-users`
- `basic-crud`

The default selection is `nextjs-elysia-auth-todos`.

## Notes

This template intentionally focuses on repository authoring rather than
auto-starting a preview app. The current repository snapshot does not include a
root `package.json`, so the template bootstraps the selected use-case directory
directly instead of relying on root workspace scripts.

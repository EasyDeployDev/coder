---
display_name: Docker (zt-ui)
description: Provision Docker workspaces for the zt-ui Zig WASM dashboard reference
icon: ../../../site/static/icon/docker.png
maintainer_github: coder
verified: false
tags: [docker, container, zig, wasm]
---

# Remote Development with [zt-ui](https://github.com/DamilolaAlao/zt-ui)

This template provisions Docker-based [Coder workspaces](https://coder.com/docs/workspaces) with the [zt-ui](https://github.com/DamilolaAlao/zt-ui) repository: a Zig immediate-mode dashboard reference targeting browser-hosted WASM.

## Prerequisites

Your Coder deployment must expose a Docker socket to the provisioner, and the `coder` user should be able to use Docker:

```sh
sudo adduser coder docker
sudo systemctl restart coder
sudo -u coder docker ps
```

## What the workspace does

- Installs Zig `0.15.2` under `~/.local` when missing (matching the upstream project's minimum toolchain).
- Clones [DamilolaAlao/zt-ui](https://github.com/DamilolaAlao/zt-ui) into `~/zt-ui` on first start, then keeps the default branch updated with `git pull --ff-only`.
- Runs `zig build serve` on `127.0.0.1:8080` (that target rebuilds the WASM bundle first when needed), exposed in the dashboard as a **zt-ui** workspace app (health endpoint `/healthz`).

## Development

SSH into the workspace, edit sources under `~/zt-ui`, and use `zig build`, `zig build test`, `zig build wasm`, and `zig build serve` per the upstream [README](https://github.com/DamilolaAlao/zt-ui/blob/main/README.md).

Persistent data lives on the `/home/coder` Docker volume (`~/zt-ui`, local Zig install, git state).

> **Note**
> Edit the Terraform to swap the Git URL, Zig version, or port if you fork the project.

terraform {
  required_providers {
    coder = {
      source = "coder/coder"
    }
    docker = {
      source = "kreuzwerker/docker"
    }
  }
}

locals {
  zt_repo = "https://github.com/DamilolaAlao/zt-ui.git"
}

variable "docker_socket" {
  default     = ""
  description = "(Optional) Docker socket URI"
  type        = string
}

provider "docker" {
  host = var.docker_socket != "" ? var.docker_socket : null
}

data "coder_provisioner" "me" {}
data "coder_workspace" "me" {}
data "coder_workspace_owner" "me" {}

resource "coder_agent" "main" {
  arch = data.coder_provisioner.me.arch
  os   = "linux"

  startup_script = <<-EOT
    set -e

    if [ ! -f ~/.init_done ]; then
      cp -rT /etc/skel ~
      touch ~/.init_done
    fi

    ZIG_VER=0.15.2
    case "$(uname -m)" in
      x86_64)
        ZIG_ARCH=x86_64
        ;;
      aarch64|arm64)
        ZIG_ARCH=aarch64
        ;;
      *)
        echo >&2 "Unsupported machine architecture for Zig."
        exit 1
        ;;
    esac
    ZIG_DIR="$HOME/.local/zig-linux-$${ZIG_ARCH}-$${ZIG_VER}"
    export PATH="$${ZIG_DIR}:$PATH"
    if [ ! -x "$ZIG_DIR/zig" ]; then
      mkdir -p "$HOME/.local"
      zig_tar=$(mktemp)
      curl -fsSL "https://ziglang.org/download/$${ZIG_VER}/zig-linux-$${ZIG_ARCH}-$${ZIG_VER}.tar.xz" -o "$zig_tar"
      tar -xJf "$zig_tar" -C "$HOME/.local"
      rm -f "$zig_tar"
    fi

    if [ ! -d "$HOME/zt-ui/.git" ]; then
      git clone "${local.zt_repo}" "$HOME/zt-ui"
    fi

    cd "$HOME/zt-ui"
    git pull --ff-only || true

    if [ -f /tmp/zt-ui-serve.pid ]; then
      kill "$(cat /tmp/zt-ui-serve.pid)" 2>/dev/null || true
    fi
    nohup env ZT_UI_HOST=127.0.0.1 ZT_UI_PORT=8080 zig build serve \
      >/tmp/zt-ui-serve.log 2>&1 &
    echo $! >/tmp/zt-ui-serve.pid
  EOT

  env = {
    GIT_AUTHOR_NAME     = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
    GIT_AUTHOR_EMAIL    = data.coder_workspace_owner.me.email
    GIT_COMMITTER_NAME  = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
    GIT_COMMITTER_EMAIL = data.coder_workspace_owner.me.email
  }

  metadata {
    display_name = "CPU Usage"
    key          = "0_cpu_usage"
    script       = "coder stat cpu"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "RAM Usage"
    key          = "1_ram_usage"
    script       = "coder stat mem"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "Home Disk"
    key          = "3_home_disk"
    script       = "coder stat disk --path $${HOME}"
    interval     = 60
    timeout      = 1
  }
}

resource "coder_app" "zt-ui" {
  agent_id     = coder_agent.main.id
  slug         = "zt-ui"
  display_name = "zt-ui"
  url          = "http://localhost:8080"
  icon         = "/icon/auto-dev-server.svg"
  subdomain    = false
  share        = "owner"

  healthcheck {
    url       = "http://localhost:8080/healthz"
    interval  = 5
    threshold = 30
  }
}

resource "docker_volume" "home_volume" {
  name = "coder-${data.coder_workspace.me.id}-home"
  lifecycle {
    ignore_changes = all
  }
  labels {
    label = "coder.owner"
    value = data.coder_workspace_owner.me.name
  }
  labels {
    label = "coder.owner_id"
    value = data.coder_workspace_owner.me.id
  }
  labels {
    label = "coder.workspace_id"
    value = data.coder_workspace.me.id
  }
  labels {
    label = "coder.workspace_name_at_creation"
    value = data.coder_workspace.me.name
  }
}

resource "docker_container" "workspace" {
  count      = data.coder_workspace.me.start_count
  image      = "codercom/enterprise-base:ubuntu"
  name       = "coder-${data.coder_workspace_owner.me.name}-${lower(data.coder_workspace.me.name)}"
  hostname   = data.coder_workspace.me.name
  entrypoint = ["sh", "-c", replace(coder_agent.main.init_script, "/localhost|127\\.0\\.0\\.1/", "host.docker.internal")]
  env        = ["CODER_AGENT_TOKEN=${coder_agent.main.token}"]
  host {
    host = "host.docker.internal"
    ip   = "host-gateway"
  }
  volumes {
    container_path = "/home/coder"
    volume_name    = docker_volume.home_volume.name
    read_only      = false
  }

  labels {
    label = "coder.owner"
    value = data.coder_workspace_owner.me.name
  }
  labels {
    label = "coder.owner_id"
    value = data.coder_workspace_owner.me.id
  }
  labels {
    label = "coder.workspace_id"
    value = data.coder_workspace.me.id
  }
  labels {
    label = "coder.workspace_name"
    value = data.coder_workspace.me.name
  }
}

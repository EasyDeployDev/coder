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
  repo_url        = "https://github.com/EasyDeployDev/nanodb-orm-todos.git"
  repo_dir        = "/home/coder/nanodb-orm-todos"
  preview_port    = 3000
  bun_install     = "/home/coder/.bun"
  workspace_image = "codercom/enterprise-node:ubuntu"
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

    export BUN_INSTALL="${local.bun_install}"
    export PATH="$${BUN_INSTALL}/bin:$PATH"

    if [ ! -x "$${BUN_INSTALL}/bin/bun" ]; then
      curl -fsSL https://bun.sh/install | bash
    fi

    if [ ! -d "${local.repo_dir}/.git" ]; then
      git clone "${local.repo_url}" "${local.repo_dir}"
    fi

    cd "${local.repo_dir}"

    if [ -z "$(git status --porcelain --untracked-files=no)" ] && \
      [ -z "$(git log --branches --not --remotes)" ]; then
      git pull --ff-only || true
    else
      echo "Repository has local changes or unpushed commits. Skipping pull."
    fi

    mkdir -p data

    if [ ! -d node_modules ] || [ bun.lock -nt node_modules/.coder-bun-install ]; then
      bun install --frozen-lockfile
      mkdir -p node_modules
      touch node_modules/.coder-bun-install
    fi

    if [ -f /tmp/nanodb-orm-todos.pid ]; then
      kill "$(cat /tmp/nanodb-orm-todos.pid)" 2>/dev/null || true
    fi

    nohup env \
      FORCE_LOCAL_DB=true \
      DATABASE_PATH=./data/todos.db \
      PORT=${local.preview_port} \
      bun dev >/tmp/nanodb-orm-todos.log 2>&1 &
    echo $! >/tmp/nanodb-orm-todos.pid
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

module "code-server" {
  count   = data.coder_workspace.me.start_count
  source  = "registry.coder.com/coder/code-server/coder"
  version = "~> 1.0"

  agent_id = coder_agent.main.id
  order    = 1
}

resource "coder_app" "preview" {
  agent_id     = coder_agent.main.id
  slug         = "preview"
  display_name = "nanodb-orm Todos"
  icon         = "/icon/nodejs.svg"
  url          = "http://localhost:${local.preview_port}"
  share        = "owner"
  subdomain    = true
  open_in      = "tab"
  order        = 0

  healthcheck {
    url       = "http://localhost:${local.preview_port}/"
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
  count    = data.coder_workspace.me.start_count
  image    = local.workspace_image
  name     = "coder-${data.coder_workspace_owner.me.name}-${lower(data.coder_workspace.me.name)}"
  hostname = data.coder_workspace.me.name
  user     = "coder"

  entrypoint = [
    "sh",
    "-c",
    replace(coder_agent.main.init_script, "/localhost|127\\.0\\.0\\.1/", "host.docker.internal"),
  ]

  env = ["CODER_AGENT_TOKEN=${coder_agent.main.token}"]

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

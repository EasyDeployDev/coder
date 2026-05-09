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
  repo_url             = "https://github.com/triggerdotdev/trigger.dev.git"
  repo_dir             = "/home/coder/trigger.dev"
  preview_port         = 3030
  pnpm_version         = "10.23.0"
  workspace_image_name = "coder-trigger-dev:latest"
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

    sudo service docker start

    attempt=0
    until docker info >/dev/null 2>&1; do
      attempt=$((attempt + 1))
      if [ "$attempt" -ge 30 ]; then
        echo "Docker daemon failed to start." >&2
        exit 1
      fi
      sleep 2
    done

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

    ln -sfn "${local.repo_dir}" "$HOME/project"

    corepack enable
    corepack prepare pnpm@${local.pnpm_version} --activate

    if [ ! -f .env ]; then
      cp .env.example .env
      {
        echo ""
        echo "# coder workspace generated secrets"
        echo "SESSION_SECRET=$(openssl rand -hex 16)"
        echo "MAGIC_LINK_SECRET=$(openssl rand -hex 16)"
        echo "ENCRYPTION_KEY=$(openssl rand -hex 16)"
      } >> .env
    fi

    if [ ! -d node_modules ] || \
      [ package.json -nt node_modules/.coder-pnpm-install ] || \
      [ pnpm-lock.yaml -nt node_modules/.coder-pnpm-install ] || \
      [ pnpm-workspace.yaml -nt node_modules/.coder-pnpm-install ]; then
      pnpm install --frozen-lockfile
      mkdir -p node_modules
      touch node_modules/.coder-pnpm-install
    fi

    pnpm run docker >/tmp/trigger-dev-services.log 2>&1

    attempt=0
    until pnpm run db:migrate >/tmp/trigger-dev-migrate.log 2>&1; do
      attempt=$((attempt + 1))
      if [ "$attempt" -ge 20 ]; then
        cat /tmp/trigger-dev-migrate.log >&2 || true
        exit 1
      fi
      sleep 5
    done

    if [ ! -f .coder-build ] || \
      [ package.json -nt .coder-build ] || \
      [ pnpm-lock.yaml -nt .coder-build ] || \
      [ turbo.json -nt .coder-build ]; then
      pnpm run build --filter webapp --filter trigger.dev --filter @trigger.dev/sdk \
        >/tmp/trigger-dev-build.log 2>&1
      touch .coder-build
    fi

    if [ -f /tmp/trigger-dev-webapp.pid ]; then
      kill "$(cat /tmp/trigger-dev-webapp.pid)" 2>/dev/null || true
    fi

    nohup pnpm run dev --filter webapp >/tmp/trigger-dev-webapp.log 2>&1 &
    echo $! >/tmp/trigger-dev-webapp.pid
  EOT

  env = {
    GIT_AUTHOR_NAME     = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
    GIT_AUTHOR_EMAIL    = data.coder_workspace_owner.me.email
    GIT_COMMITTER_NAME  = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
    GIT_COMMITTER_EMAIL = data.coder_workspace_owner.me.email
  }

  metadata {
    display_name = "Node Version"
    key          = "0_node_version"
    script       = "node --version"
    interval     = 60
    timeout      = 1
  }

  metadata {
    display_name = "pnpm Version"
    key          = "1_pnpm_version"
    script       = "cd ${local.repo_dir} && corepack pnpm --version"
    interval     = 60
    timeout      = 1
  }

  metadata {
    display_name = "Webapp Status"
    key          = "2_webapp_status"
    script       = "curl -fsS http://localhost:${local.preview_port}/ >/dev/null && echo ready || echo starting"
    interval     = 15
    timeout      = 2
  }

  metadata {
    display_name = "CPU Usage"
    key          = "3_cpu_usage"
    script       = "coder stat cpu"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "RAM Usage"
    key          = "4_ram_usage"
    script       = "coder stat mem"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "Home Disk"
    key          = "5_home_disk"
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
  folder   = local.repo_dir
  order    = 1
}

resource "coder_app" "webapp" {
  agent_id     = coder_agent.main.id
  slug         = "trigger-webapp"
  display_name = "Trigger.dev Webapp"
  icon         = "/icon/nodejs.svg"
  url          = "http://localhost:${local.preview_port}"
  share        = "owner"
  subdomain    = true
  open_in      = "tab"
  order        = 0

  healthcheck {
    url       = "http://localhost:${local.preview_port}/"
    interval  = 10
    threshold = 60
  }
}

resource "docker_image" "workspace" {
  name         = local.workspace_image_name
  keep_locally = true

  build {
    context    = path.module
    dockerfile = "Dockerfile"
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

resource "docker_volume" "docker_volume" {
  name = "coder-${data.coder_workspace.me.id}-docker"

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
  image      = docker_image.workspace.image_id
  name       = "coder-${data.coder_workspace_owner.me.name}-${lower(data.coder_workspace.me.name)}"
  hostname   = data.coder_workspace.me.name
  user       = "coder"
  privileged = true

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

  volumes {
    container_path = "/var/lib/docker"
    volume_name    = docker_volume.docker_volume.name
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

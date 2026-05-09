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
  repo_url        = "https://github.com/EasyDeployDev/nanodb-orm-examples.git"
  repo_dir        = "/home/coder/nanodb-orm-examples"
  workspace_image = "codercom/enterprise-node:ubuntu"
  selected_dir    = "${local.repo_dir}/use-cases/${data.coder_parameter.use_case.value}"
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

data "coder_parameter" "use_case" {
  name         = "use_case"
  display_name = "Example Use-case"
  description  = "Select the nanodb-orm example folder to open and bootstrap."
  type         = "string"
  form_type    = "dropdown"
  default      = "nextjs-elysia-auth-todos"
  mutable      = true
  icon         = "/icon/nodejs.svg"
  order        = 1

  option {
    name  = "Next.js + Elysia Auth Todos"
    value = "nextjs-elysia-auth-todos"
    icon  = "/icon/nodejs.svg"
  }

  option {
    name  = "Express API Users"
    value = "express-api-users"
    icon  = "/icon/nodejs.svg"
  }

  option {
    name  = "Basic CRUD"
    value = "basic-crud"
    icon  = "/icon/database.svg"
  }
}

resource "coder_agent" "main" {
  arch = data.coder_provisioner.me.arch
  os   = "linux"

  startup_script = <<-EOT
    set -e

    if [ ! -f ~/.init_done ]; then
      cp -rT /etc/skel ~
      touch ~/.init_done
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

    ln -sfn "${local.selected_dir}" "$HOME/project"

    if [ -f "${local.selected_dir}/package.json" ]; then
      cd "${local.selected_dir}"

      if [ ! -d node_modules ] || \
        [ package.json -nt node_modules/.coder-npm-install ] || \
        ( [ -f package-lock.json ] && [ package-lock.json -nt node_modules/.coder-npm-install ] ); then
        npm install --no-audit --no-fund
        mkdir -p node_modules
        touch node_modules/.coder-npm-install
      fi
    fi
  EOT

  env = {
    GIT_AUTHOR_NAME     = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
    GIT_AUTHOR_EMAIL    = data.coder_workspace_owner.me.email
    GIT_COMMITTER_NAME  = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
    GIT_COMMITTER_EMAIL = data.coder_workspace_owner.me.email
  }

  metadata {
    display_name = "Selected Use-case"
    key          = "0_use_case"
    script       = "readlink $${HOME}/project | sed 's#^$${HOME}/##'"
    interval     = 60
    timeout      = 1
  }

  metadata {
    display_name = "CPU Usage"
    key          = "1_cpu_usage"
    script       = "coder stat cpu"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "RAM Usage"
    key          = "2_ram_usage"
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

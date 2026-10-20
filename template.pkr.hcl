packer {
  required_plugins {
    amazon = {
      version = ">= 1.0.0"
      source  = "github.com/hashicorp/amazon"
    }
  }
}

# --- Secret Variables ---
variable "cortex_api_url" {
  type    = string
  default = "${env("CORTEX_API_URL")}"
}

variable "aws_session_token" {
  type      = string
  sensitive = true
  default   = "${env("AWS_SESSION_TOKEN")}"
}

variable "cortex_access_key" {
  type      = string
  sensitive = true
  default   = "${env("CORTEX_ACCESS_KEY")}"
}

variable "cortex_access_key_id" {
  type      = string
  sensitive = true
  default   = "${env("CORTEX_ACCESS_KEY_ID")}"
}

variable "cortex_install_token" {
  type      = string
  sensitive = true
  default   = "${env("CORTEX_INSTALL_TOKEN")}"
}

# --- AWS EBS Source Definition (Linux Example) ---
source "amazon-ebs" "ubuntu_golden_image" {
  ami_name      = "ubuntu-golden-cortex-{{timestamp}}"
  instance_type = "t3.micro"
  region        = "us-east-1"
  ssh_username  = "ubuntu"

  source_ami_filter {
    filters = {
      name                = "ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"
      root-device-type    = "ebs"
      virtualization-type = "hvm"
    }
    most_recent = true
    owners      = ["099720109477"]
  }
}

# --- Build Block ---
build {
  name    = "cortex-agent-installer-builder"
  sources = ["source.amazon-ebs.ubuntu_golden_image"]

  # Step 1: Upload the codebase (CortexClient, AgentInstaller, Utils, runner_script)
  provisioner "file" {
    source      = "./"
    destination = "/tmp/cortex_installer"
  }

  # Step 2: Install dependencies and execute runner script (Linux)
  provisioner "shell" {
    environment_vars = [
      "CORTEX_API_URL=${var.cortex_api_url}",
      "CORTEX_ACCESS_KEY=${var.cortex_access_key}",
      "CORTEX_ACCESS_KEY_ID=${var.cortex_access_key_id}",
      "CORTEX_INSTALL_TOKEN=${var.cortex_install_token}"
    ]
    inline = [
      "echo '==> Installing Python requirements...'",
      "sudo apt-get update -y && sudo apt-get install -y python3 python3-pip",
      "sudo pip3 install aiohttp certifi truststore",

      "echo '==> Executing AgentInstaller runner script...'",
      "cd /tmp/cortex_installer",
      "sudo -E python3 runner_script.py",

      "echo '==> Cleaning up provisioner files...'",
      "rm -rf /tmp/cortex_installer"
    ]
  }

  # --- Alternative: Windows Provisioner Block ---
  # Uncomment the following block if you are building a Windows AMI:
  #
  # provisioner "file" {
  #   source      = "./"
  #   destination = "C:\\Windows\\Temp\\cortex_installer"
  # }
  #
  # provisioner "powershell" {
  #   environment_vars = [
  #     "CORTEX_API_URL=${var.cortex_api_url}",
  #     "CORTEX_ACCESS_KEY=${var.cortex_access_key}",
  #     "CORTEX_ACCESS_KEY_ID=${var.cortex_access_key_id}",
  #     "CORTEX_INSTALL_TOKEN=${var.cortex_install_token}"
  #   ]
  #   inline = [
  #     "Set-Location C:\\Windows\\Temp\\cortex_installer",
  #     "pip install aiohttp certifi truststore",
  #     "python runner_script.py",
  #     "Remove-Item -Recurse -Force C:\\Windows\\Temp\\cortex_installer"
  #   ]
  # }
}

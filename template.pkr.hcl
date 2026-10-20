packer {
  required_plugins {
    amazon = {
      version = ">= 1.0.0"
      source  = "github.com/hashicorp/amazon"
    }
  }
}

# --- Variables ---
variable "cortex_install_token" {
  type      = string
  sensitive = true
  default   = "${env("CORTEX_INSTALL_TOKEN")}"
}

variable "cortex_distribution_url" {
  type    = string
  default = "${env("CORTEX_DISTRIBUTION_URL")}"
}

variable "cortex_api_url" {
  type    = string
  default = "${env("CORTEX_API_URL")}"
}

variable "cortex_key" {
  type      = string
  sensitive = true
  default   = "${env("CORTEX_KEY")}"
}

variable "cortex_key_id" {
  type      = string
  sensitive = true
  default   = "${env("CORTEX_KEY_ID")}"
}

# --- Source Configuration (Linux) ---
source "amazon-ebs" "ubuntu_builder" {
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
  name    = "cortex-golden-image-builder"
  sources = ["source.amazon-ebs.ubuntu_builder"]

  # Step 1: Upload Python scripts to the build instance
  provisioner "file" {
    source      = "./scripts/"
    destination = "/tmp/cortex_scripts"
  }

  # Step 2: Install dependencies and execute Python installer (Linux)
  provisioner "shell" {
    environment_vars = [
      "CORTEX_INSTALL_TOKEN=${var.cortex_install_token}",
      "CORTEX_DISTRIBUTION_URL=${var.cortex_distribution_url}",
      "CORTEX_API_URL=${var.cortex_api_url}",
      "CORTEX_KEY=${var.cortex_key}",
      "CORTEX_KEY_ID=${var.cortex_key_id}"
    ]
    inline = [
      "echo '==> Installing Python requirements...'",
      "sudo apt-get update -y && sudo apt-get install -y python3 python3-pip",
      "sudo pip3 install aiohttp certifi truststore",

      "echo '==> Executing Cortex XDR Automation Script...'",
      "cd /tmp/cortex_scripts",
      "sudo -E python3 run_cortex.py",

      "echo '==> Cleanup provisioner workspace...'",
      "rm -rf /tmp/cortex_scripts"
    ]
  }

  # --- Alternative: Windows Provisioner Block ---
  # Uncomment the following blocks if building a Windows Image:
  #
  # provisioner "file" {
  #   source      = "./scripts/"
  #   destination = "C:\\Windows\\Temp\\cortex_scripts"
  # }
  #
  # provisioner "powershell" {
  #   environment_vars = [
  #     "CORTEX_INSTALL_TOKEN=${var.cortex_install_token}",
  #     "CORTEX_DISTRIBUTION_URL=${var.cortex_distribution_url}"
  #   ]
  #   inline = [
  #     "Set-Location C:\\Windows\\Temp\\cortex_scripts",
  #     "pip install aiohttp certifi truststore",
  #     "python run_cortex.py",
  #     "Remove-Item -Recurse -Force C:\\Windows\\Temp\\cortex_scripts"
  #   ]
  # }
}

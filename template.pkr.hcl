packer {
  required_plugins {
    amazon = {
      version = ">= 1.0.0"
      source  = "github.com/hashicorp/amazon"
    }
  }
}

variable "cortex_api_url" {
  type    = string
  default = "${env("CORTEX_API_URL")}"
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

source "amazon-ebs" "ubuntu_golden_image" {
  ami_name      = "ubuntu-golden-cortex-{{timestamp}}"
  instance_type = "t3.micro"
  region        = "us-east-2"
  ssh_username  = "ubuntu"

  vpc_id                      = "vpc-08a621d8aa367cae1"
  subnet_id                   = "subnet-0f41ae608d287570d"
  associate_public_ip_address = true

  # Avoid dynamic security group creation if blocked by SCP
  # security_group_id         = sg-0b6814982f58c3fd6"

  source_ami_filter {
    filters = {
      name                = "ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"
      root-device-type    = "ebs"
      virtualization-type = "hvm"
    }
    most_recent = true
    owners      = ["099720109477"]
  }

  # Mandatory tags required by Torque / Corporate SCP
  run_tags = {
    Name        = "Packer-Cortex-Builder"
    Owner       = "anin@paloaltonetworks.com"
    Environment = "Development"
  }

  run_volume_tags = {
    Name        = "Packer-Cortex-Builder-Volume"
    Owner       = "anin@paloaltonetworks.com"
    Environment = "Development"
  }
}

build {
  name    = "cortex-golden-image-builder"
  sources = ["source.amazon-ebs.ubuntu_golden_image"]

  # Upload workspace code into the temporary builder VM
  provisioner "file" {
    source      = "./CortexGI"
    destination = "/tmp/cortex_installer"
  }

  # Run installation & Cytool preparation inside the cloud VM
  provisioner "shell" {
    environment_vars = [
      "CORTEX_API_URL=${var.cortex_api_url}",
      "CORTEX_ACCESS_KEY=${var.cortex_access_key}",
      "CORTEX_ACCESS_KEY_ID=${var.cortex_access_key_id}",
      "CORTEX_INSTALL_TOKEN=${var.cortex_install_token}"
    ]
    inline = [
      "echo '==> Installing Python dependencies on build VM...'",
      "sudo apt-get update -y && sudo apt-get install -y python3 python3-pip",
      "sudo pip3 install aiohttp certifi truststore platformdirs",

      "echo '==> Running Cortex XDR Agent download and Golden Image Prep...'",
      "cd /tmp/cortex_installer",
      "sudo -E python3 run_cortex.py",

      "echo '==> Workspace cleanup...'",
      "rm -rf /tmp/cortex_installer"
    ]
  }
}

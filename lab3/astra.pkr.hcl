
packer {
  required_plugins {
    qemu = {
      version = "= 1.1.8"
      source  = "github.com/hashicorp/qemu"
    }

    vagrant = {
      version = "= 1.1.7"
      source  = "github.com/hashicorp/vagrant"
    }
  }
}

variable "disk_path" {
  type    = string
  default = "~/astra-lab3-media/astra-base.qcow2"
}

variable "disk_sha256" {
  type = string
}

variable "ssh_password" {
  type      = string
  sensitive = true
}

source "qemu" "astra" {
  iso_url      = pathexpand(var.disk_path)
  iso_checksum = "sha256:${var.disk_sha256}"

  disk_image       = true
  skip_resize_disk = true
  disk_interface   = "ide"
  format           = "qcow2"

  accelerator       = "kvm"
  machine_type      = "q35"
  efi_boot          = true
  efi_firmware_code = "/usr/share/OVMF/OVMF_CODE_4M.fd"
  efi_firmware_vars = "/usr/share/OVMF/OVMF_VARS_4M.fd"
  efi_drop_efivars  = true
  cpus              = 2
  memory            = 4096
  headless          = true

  net_device = "virtio-net"

  vm_name          = "astra-linux"
  output_directory = "output-astra"

  ssh_username = "astra"
  ssh_password = var.ssh_password
  ssh_timeout  = "8m"

  shutdown_command = "sudo -n /sbin/shutdown -P now"
}

build {
  sources = ["source.qemu.astra"]

  provisioner "file" {
    source      = pathexpand("~/.ssh/astra-lab3.pub")
    destination = "/tmp/astra-lab3.pub"
  }

  provisioner "shell" {
    inline = [
      "set -e",
      "sudo -n true",
      "cat /etc/os-release",
      "install -d -m 700 ~/.ssh",
      "touch ~/.ssh/authorized_keys",
      "cat /tmp/astra-lab3.pub >> ~/.ssh/authorized_keys",
      "chmod 600 ~/.ssh/authorized_keys",
      "rm /tmp/astra-lab3.pub"
    ]
  }

  post-processor "vagrant" {
    output              = "artifacts/astra-1.8.7-libvirt.box"
    provider_override   = "libvirt"
    keep_input_artifact = false
  }
}

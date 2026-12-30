# ═══════════════════════════════════════════════════════════════════
# Rocky Linux 9 Base Golden Image — Packer/KVM Build
# v1.3.0 — Base OS only, STIG hardening applied post-deploy
# ═══════════════════════════════════════════════════════════════════
#
# Usage:
#   packer init rocky9-stig.pkr.hcl
#   packer validate rocky9-stig.pkr.hcl
#   packer build rocky9-stig.pkr.hcl
#
# ═══════════════════════════════════════════════════════════════════

packer {
  required_plugins {
    qemu = {
      version = ">= 1.1.0"
      source  = "github.com/hashicorp/qemu"
    }
  }
}

# ── Variables ─────────────────────────────────────────────────────

variable "iso_url" {
  type    = string
  default = "../images/Rocky-9-latest-x86_64-dvd.iso"
}

variable "iso_checksum" {
  type    = string
  default = "file:../images/Rocky-9-latest-x86_64-dvd.iso.CHECKSUM"
}

variable "output_dir" {
  type    = string
  default = "../output"
}

variable "vm_name" {
  type    = string
  default = "rocky9-stig"
}

variable "disk_size" {
  type    = string
  default = "40G"
}

variable "memory" {
  type    = number
  default = 4096
}

variable "cpus" {
  type    = number
  default = 2
}

variable "ssh_private_key" {
  type    = string
  default = "packer_ecdsa"
}

# ── Source: QEMU/KVM ──────────────────────────────────────────────

source "qemu" "rocky9_stig" {
  iso_url              = var.iso_url
  iso_checksum         = var.iso_checksum
  accelerator          = "kvm"
  headless             = true
  cpus                 = var.cpus
  memory               = var.memory
  disk_size            = var.disk_size
  format               = "qcow2"
  disk_interface       = "virtio"
  net_device           = "virtio-net"
  qemuargs             = [["-cpu", "host"]]
  output_directory     = var.output_dir
  vm_name              = "${var.vm_name}.qcow2"

  http_directory       = "http"
  ssh_username         = "packer"
  ssh_password         = "PackerBuildOnly!TempKey"
  ssh_private_key_file = var.ssh_private_key
  ssh_timeout          = "30m"
  shutdown_command      = "echo 'PackerBuildOnly!TempKey' | sudo -S systemctl poweroff"

  boot_wait = "5s"
  boot_command = [
    "<tab><wait>",
    " inst.text inst.ks=http://{{ .HTTPIP }}:{{ .HTTPPort }}/ks.cfg<enter>"
  ]
}

# ── Build ─────────────────────────────────────────────────────────

build {
  sources = ["source.qemu.rocky9_stig"]

  # 1. Wait for system to settle
  provisioner "shell" {
    execute_command = "echo 'PackerBuildOnly!TempKey' | sudo -S bash '{{ .Path }}'"
    remote_folder   = "/home/packer"
    inline = [
      "echo 'Waiting for system to settle...'",
      "cloud-init status --wait || true",
      "sleep 5"
    ]
  }

  # 2. Basic system configuration (no STIG — that's day-2)
  provisioner "shell" {
    execute_command = "echo 'PackerBuildOnly!TempKey' | sudo -S bash '{{ .Path }}'"
    remote_folder   = "/home/packer"
    inline = [
      "echo '=== Base system configuration ==='",
      "",
      "# Verify sancus user exists",
      "id sancus && echo 'sancus user OK' || echo 'WARNING: sancus user missing'",
      "",
      "# Verify SSH keys",
      "ls -la /home/sancus/.ssh/authorized_keys && echo 'sancus SSH key OK' || echo 'WARNING: sancus SSH key missing'",
      "",
      "# Verify STIG partitions",
      "echo '=== Partition layout ==='",
      "df -h | grep vg_sys",
      "",
      "# Verify SELinux",
      "getenforce",
      "",
      "# Verify firewalld",
      "firewall-cmd --list-all",
      "",
      "echo '=== Base config complete ==='"
    ]
  }

  # 3. Sysprep — clean machine identity
  provisioner "shell" {
    execute_command = "echo 'PackerBuildOnly!TempKey' | sudo -S bash '{{ .Path }}'"
    remote_folder   = "/home/packer"
    inline = [
      "echo '=== Sysprep: cleaning machine identity ==='",
      "",
      "# Clear machine-id (regenerated on first boot via cloud-init)",
      "truncate -s 0 /etc/machine-id",
      "rm -f /var/lib/dbus/machine-id",
      "",
      "# Keep SSH host keys — deleting causes sshd crash on deploy",
      "# Host keys will be rotated during make harden",
      "",
      "# Clear cloud-init state (runs fresh on next boot)",
      "cloud-init clean --logs",
      "",
      "# Clear temp and logs from build",
      "rm -f /root/ks-post.log",
      "dnf clean all",
      "rm -rf /var/cache/dnf",
      "",
      "echo '=== Sysprep complete ==='"
    ]
  }
}

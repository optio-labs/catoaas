# ═══════════════════════════════════════════════════════════════════
# Enclave Workload VMs — STIG Rocky 9 on Neptune KVM
# Provider: dmacvicar/libvirt v0.9.9 (libvirt XML schema API)
# ═══════════════════════════════════════════════════════════════════

terraform {
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9"
    }
  }
}

provider "libvirt" {
  uri = "qemu+ssh://sancus@neptune/system"
}

# ── Variables ─────────────────────────────────────────────────────

variable "golden_image" {
  description = "Path to STIG-hardened QCOW2 on gemini"
  type        = string
  default     = "/apps/sancus/optio-labs/infrastructure/optiolabs/iac/releases/rocky9-stig-1.0.0/rocky9-stig.qcow2"
}

variable "enclave_network" {
  description = "Libvirt network for enclave VMs"
  type        = string
  default     = "enclave"
}

variable "vms" {
  description = "Enclave VM definitions"
  type = map(object({
    memory  = number
    vcpus   = number
    disk_gb = number
    ip      = string
    mac     = string
  }))
  default = {
    openbao = {
      memory  = 2048
      vcpus   = 2
      disk_gb = 40
      ip      = "192.168.123.61"
      mac     = "52:54:00:e0:00:61"
    }
  }
}

# ── Base Volume (upload golden image) ─────────────────────────────

resource "libvirt_volume" "golden" {
  name = "rocky9-stig-base.qcow2"
  pool = "images"

  create = {
    content = {
      url = "file://${var.golden_image}"
    }
  }

  target = {
    format = {
      type = "qcow2"
    }
  }
}

# ── Per-VM Volumes (copy-on-write from golden) ────────────────────

resource "libvirt_volume" "vm_disk" {
  for_each = var.vms

  name     = "${each.key}.qcow2"
  pool     = "images"
  capacity = each.value.disk_gb * 1073741824

  backing_store = {
    path = libvirt_volume.golden.path
    format = {
      type = "qcow2"
    }
  }

  target = {
    format = {
      type = "qcow2"
    }
  }
}

# ── Cloud-Init ────────────────────────────────────────────────────

resource "libvirt_cloudinit_disk" "vm_init" {
  for_each = var.vms

  name = "${each.key}-cidata"

  user_data = templatefile("${path.module}/templates/cloud-init.yml.tftpl", {
    hostname = each.key
    fqdn     = "${each.key}.optio-labs.com"
  })

  meta_data = yamlencode({
    instance-id    = each.key
    local-hostname = each.key
  })

  network_config = templatefile("${path.module}/templates/network-config.yml.tftpl", {
    ip_address = each.value.ip
    gateway    = "192.168.123.1"
    dns        = "192.168.123.1"
  })
}

resource "libvirt_volume" "vm_cloudinit" {
  for_each = var.vms

  name = "${each.key}-cidata.iso"
  pool = "images"

  create = {
    content = {
      url = libvirt_cloudinit_disk.vm_init[each.key].path
    }
  }

  target = {
    format = {
      type = "iso"
    }
  }
}

# ── VM Domains (with vTPM 2.0) ────────────────────────────────────

resource "libvirt_domain" "enclave_vm" {
  for_each = var.vms

  name        = each.key
  type        = "kvm"
  memory      = each.value.memory * 1024  # convert MiB to KiB
  memory_unit = "KiB"
  vcpu        = each.value.vcpus

  os = {
    type = "hvm"
  }

  devices = {
    disks = [
      {
        source = {
          volume = {
            pool   = "images"
            volume = libvirt_volume.vm_disk[each.key].name
          }
        }
        target = {
          dev = "vda"
          bus = "virtio"
        }
        driver = {
          name = "qemu"
          type = "qcow2"
        }
      },
      {
        device = "cdrom"
        source = {
          volume = {
            pool   = "images"
            volume = libvirt_volume.vm_cloudinit[each.key].name
          }
        }
        target = {
          dev = "sda"
          bus = "sata"
        }
        read_only = true
      }
    ]

    interfaces = [
      {
        source = {
          network = {
            network = var.enclave_network
          }
        }
        mac = {
          address = each.value.mac
        }
        model = {
          type = "virtio"
        }
      }
    ]

    tpms = [
      {
        backend = {
          emulator = {
            version = "2.0"
          }
        }
      }
    ]

    consoles = [
      {
        target = {
          type = "serial"
          port = 0
        }
      }
    ]

    serials = [
      {
        target = {
          port = 0
        }
      }
    ]
  }

  # Fix seclabel and permissions — Terraform provider doesn't add these
  provisioner "local-exec" {
    command = <<-EOT
      ssh sancus@neptune "
        sudo chmod 644 /var/lib/libvirt/images/${each.key}*.qcow2 /var/lib/libvirt/images/${each.key}*.iso 2>/dev/null
        sudo chown libvirt-qemu:kvm /var/lib/libvirt/images/${each.key}*.qcow2 /var/lib/libvirt/images/${each.key}*.iso 2>/dev/null
        sudo chmod 644 /var/lib/libvirt/images/rocky9-stig-base.qcow2
        sudo chown libvirt-qemu:kvm /var/lib/libvirt/images/rocky9-stig-base.qcow2
        sudo virt-xml ${each.key} --edit --security type=none 2>/dev/null || true
      "
    EOT
  }
}

# ── Outputs ───────────────────────────────────────────────────────

output "vm_names" {
  description = "Enclave VM names"
  value       = [for name, vm in libvirt_domain.enclave_vm : name]
}

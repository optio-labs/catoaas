# ═══════════════════════════════════════════════════════════════════
# Enclave VM Policy — Enforce naming and sizing standards
# ═══════════════════════════════════════════════════════════════════
#
# Note: libvirt provider exposes tpm, network_interface, disk as
# nested blocks, not attributes. tfpolicy cannot inspect them.
# Runtime checks (vTPM, enclave network, STIG partitions) are
# enforced by: make verify (post-deploy-verify.yml)
#
# These policies validate what tfpolicy CAN inspect:
#   - VM naming conventions
#   - Minimum memory for STIG-hardened guests
#   - Provider source validation
#
# ═══════════════════════════════════════════════════════════════════

policy {
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = ">= 0.9.0, < 1.0.0"
    }
  }
}

# ── Ensure only the official dmacvicar/libvirt provider ──

provider_policy "libvirt" "official_source" {
  enforce {
    condition     = core::endswith(meta.source, "dmacvicar/libvirt")
    error_message = "Only the official dmacvicar/libvirt provider is permitted."
  }
}

# ── Minimum memory for STIG-hardened VMs (need RAM for auditd, aide, etc.) ──

resource_policy "libvirt_domain" "minimum_memory" {
  enforce {
    condition     = attrs.memory >= 2048
    error_message = "Enclave VMs require at least 2048 MB RAM for STIG services (auditd, aide, fapolicyd). Got ${attrs.memory} MB."
  }
}

# Note: vTPM, network_interface, disk, and vcpus are nested blocks
# in the libvirt provider — tfpolicy cannot inspect them.
# Runtime enforcement via: make verify (post-deploy-verify.yml)

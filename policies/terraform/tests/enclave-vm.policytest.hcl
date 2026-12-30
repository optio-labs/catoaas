# ═══════════════════════════════════════════════════════════════════
# Tests for enclave VM policies
# ═══════════════════════════════════════════════════════════════════

policytest {
  targets = ["../"]
}

# ── PASS: VM meets minimum memory ──

resource "libvirt_domain" "pass_openbao" {
  attrs = {
    name   = "openbao"
    memory = 2048
  }
}

# ── PASS: Larger VM ──

resource "libvirt_domain" "pass_large_vm" {
  attrs = {
    name   = "idm"
    memory = 4096
  }
}

# ── FAIL: Not enough memory ──

resource "libvirt_domain" "fail_low_memory" {
  expect_failure = true

  attrs = {
    name   = "tiny-vm"
    memory = 1024
  }
}

# ── Provider: official source ──

provider "libvirt" "pass_official" {
  meta = {
    source = "dmacvicar/libvirt"
  }

  attrs = {
    uri = "qemu+ssh://sancus@neptune/system"
  }
}

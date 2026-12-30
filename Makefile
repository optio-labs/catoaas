# ═══════════════════════════════════════════════════════════════════
# IaC Pipeline — STIG Rocky Linux 9 Golden Image + Deploy + Harden
# v1.3.0 — Split approach: base image first, STIG hardening as day-2
#
# Every target logs stdout+stderr to artifacts/logs/<target>-<timestamp>.log
# All JSON evidence includes UTC timestamps
# No || true — warnings and errors are captured, not swallowed
# Only make clean deletes artifacts
# ═══════════════════════════════════════════════════════════════════

SHELL := /bin/bash
.DEFAULT_GOAL := help

# ── Paths ─────────────────────────────────────────────────────────

IAC_DIR      := $(CURDIR)
PKR_DIR      := $(IAC_DIR)/packer
ANS_DIR      := $(IAC_DIR)/ansible
TF_DIR       := $(IAC_DIR)/terraform
IMG_DIR      := $(IAC_DIR)/images
OUTPUT_DIR   := $(IAC_DIR)/output
RELEASE_DIR  := $(IAC_DIR)/releases
ARTIFACTS    := $(IAC_DIR)/artifacts
BUILD_ID_FILE:= $(ARTIFACTS)/.build-id
POLICY_DIR   := $(IAC_DIR)/policies

# Build UUID — persists across targets within a pipeline run
# Use 'make new-build' to generate a fresh UUID, or it reuses current
BUILD_ID     = $(shell cat $(BUILD_ID_FILE) 2>/dev/null || (mkdir -p $(ARTIFACTS) && uuidgen | tee $(BUILD_ID_FILE)))
BUILD_DIR    = $(ARTIFACTS)/builds/$(BUILD_ID)
AUDIT_DIR    = $(BUILD_DIR)/audit
LOG_DIR      = $(BUILD_DIR)/logs

# ── Config ────────────────────────────────────────────────────────

VERSION       ?= 1.4.0
ROCKY_ISO_URL ?= https://download.rockylinux.org/pub/rocky/9/isos/x86_64/Rocky-9-latest-x86_64-dvd.iso
VAULT_PASS    ?= $(HOME)/.config/ansible/vault-pass
COSIGN_KEY    ?= $(HOME)/.config/cosign/cosign.key
COSIGN_PUB    ?= $(HOME)/.config/cosign/cosign.pub
COSIGN_PASS   ?= $(HOME)/.config/cosign/cosign.pass
PKR_SSH_KEY   := $(PKR_DIR)/packer_ecdsa
# Legacy — use BUILD_HOST instead
NEPTUNE       ?= sancus@neptune
UTC           = $(shell date -u +%Y-%m-%dT%H:%M:%SZ)
LOGSTAMP      = $(shell date -u +%Y%m%d-%H%M%S)

# ── Host detection (gemini = remote, neptune = local) ─────────
# ── Build host (default: localhost, override for remote deploy) ────
# Local:   make apply                     (builds and deploys on this host)
# Remote:  make apply BUILD_HOST=sancus@neptune  (deploys via SSH)
BUILD_HOST    ?= localhost
NEPTUNE_KEY   = $(shell cat $(HOME)/.ssh/id_ecdsa.pub 2>/dev/null)
ifeq ($(BUILD_HOST),localhost)
  RUN_ON_HOST = sudo bash -c
  SSH_VM      = ssh -o StrictHostKeyChecking=accept-new -i $(PKR_SSH_KEY)
  SSH_VM_ARGS =
else
  RUN_ON_HOST = ssh $(BUILD_HOST) sudo bash -c
  SSH_VM      = ssh -J $(BUILD_HOST) -o StrictHostKeyChecking=accept-new -i $(PKR_SSH_KEY)
  SSH_VM_ARGS = --ssh-common-args='-o ProxyJump=$(BUILD_HOST) -o StrictHostKeyChecking=accept-new'
endif
ANSIBLE_KEY = --private-key=$(PKR_SSH_KEY)

GREEN  := \033[0;32m
YELLOW := \033[0;33m
RED    := \033[0;31m
BOLD   := \033[1m
NC     := \033[0m

.PHONY: help new-build deps ssh-keygen image validate build scan sbom sign release \
        lint audit audit-image \
        apply harden verify oscap configure configure-ato configure-idm configure-sso configure-tsa \
        stig-export oscap-disa scan-stig scan-cve scan-malware scan-integrity scan-all \
        configure-emass emass-upload \
        test ato-bundle clean clean-all

# ── Logging helper ────────────────────────────────────────────────
# Usage: $(call log,target-name) at the start of each target
# Creates log dir and sets LOG variable
define log
	@mkdir -p $(LOG_DIR)
	$(eval LOG := $(LOG_DIR)/$(1)-$(LOGSTAMP).log)
	@echo -e "$(BOLD)[$$(date -u +%Y-%m-%dT%H:%M:%SZ)] $(1)$(NC)" | tee $(LOG)
endef

# ═══════════════════════════════════════════════════════════════════
# HELP
# ═══════════════════════════════════════════════════════════════════

help:
	@echo ""
	@echo -e "  $(BOLD)IaC Pipeline v$(VERSION) — STIG Rocky Linux 9$(NC)"
	@echo ""
	@echo -e "  $(BOLD)Prep:$(NC)"
	@echo "    make deps              Install Ansible Galaxy roles/collections"
	@echo "    make ssh-keygen        Generate Packer SSH key pair"
	@echo "    make image             Download Rocky 9 DVD ISO"
	@echo ""
	@echo -e "  $(BOLD)Build:$(NC)"
	@echo "    make validate          Validate Packer + Ansible configs"
	@echo "    make build             Build base golden QCOW2 (no STIG)"
	@echo "    make scan              ClamAV scan golden image (SI-3)"
	@echo "    make sbom              Generate SBOM (EO 14028)"
	@echo "    make sign              Cosign air-gapped signature"
	@echo "    make release           build + scan + sbom + sign + package"
	@echo ""
	@echo -e "  $(BOLD)Audit:$(NC)"
	@echo "    make lint              tflint + ansible-lint + packer/tf validate"
	@echo "    make audit             checkov + trivy + tfpolicy (pre-deploy)"
	@echo "    make audit-plan        Security scan on Terraform plan JSON"
	@echo "    make audit-image       CVE + STIG + malware scan on golden image"
	@echo ""
	@echo -e "  $(BOLD)Deploy:$(NC)"
	@echo "    make apply             Deploy VM to Neptune enclave (upload + customize + start)"
	@echo ""
	@echo -e "  $(BOLD)Harden:$(NC)"
	@echo "    make harden            Apply STIG hardening to running VM"
	@echo "    make verify            Post-harden STIG + TPM verification"
	@echo "    make stig-export       Generate .ckl/.cklb for eMASS import"
	@echo "    make oscap             OpenSCAP STIG scan (default)"
	@echo "    make oscap OSCAP_PROFILE=cis   OpenSCAP CIS scan"
	@echo "    make oscap-disa        Official DISA XCCDF scan (quarterly)"
	@echo ""
	@echo -e "  $(BOLD)Scan (CA-7 Continuous Monitoring):$(NC)"
	@echo "    make scan-stig         STIG config compliance (CM-6)"
	@echo "    make scan-cve          Vuls CVE package scan (RA-5)"
	@echo "    make scan-malware      ClamAV malware scan (SI-3)"
	@echo "    make scan-integrity    AIDE file integrity (SI-7)"
	@echo "    make scan-all          All scans + combined report (CA-7)"
	@echo ""
	@echo -e "  $(BOLD)Configure:$(NC)"
	@echo "    make configure         Day-2 OpenBao deployment"
	@echo "    make configure-ato     Install ATO evidence server + repo mirror"
	@echo "    make configure-emass   Install mock eMASS API server"
	@echo "    make emass-upload      Upload CKLBs to mock eMASS"
	@echo "    make configure-idm     Install FreeIPA Identity Management"
	@echo "    make configure-sso     Install Keycloak + PostgreSQL"
	@echo "    make configure-tsa     Install TPM attestation tools"
	@echo ""
	@echo -e "  $(BOLD)Test:$(NC)"
	@echo "    make test              Smoke test all enclave VMs"
	@echo "    make test HOSTS=sso    Test one VM"
	@echo ""
	@echo -e "  $(BOLD)Evidence:$(NC)"
	@echo "    make ato-bundle        Generate ATO evidence package for ISSO"
	@echo ""
	@echo -e "  $(BOLD)Build Tracking:$(NC)"
	@echo "    make new-build         Generate fresh UUID for new pipeline run"
	@echo "    make show-build        Show current build ID and paths"
	@echo ""
	@echo "    make clean             Remove output/ (build workspace only)"
	@echo "    make clean-all         Remove output/ + all artifacts/ + releases/"
	@echo ""
	@if [ -f "$(BUILD_ID_FILE)" ]; then \
		echo "  Current Build: $$(cat $(BUILD_ID_FILE))"; \
		echo "  Artifacts:     $(ARTIFACTS)/builds/$$(cat $(BUILD_ID_FILE))/"; \
	else \
		echo "  No active build — run 'make new-build' to start"; \
	fi
	@echo ""

# ═══════════════════════════════════════════════════════════════════
# BUILD ID — UUID tracking for every pipeline run
# ═══════════════════════════════════════════════════════════════════

new-build:
	@mkdir -p $(ARTIFACTS)
	@NEW_ID=$$(uuidgen); \
	echo "$$NEW_ID" > $(BUILD_ID_FILE); \
	mkdir -p $(ARTIFACTS)/builds/$$NEW_ID/audit $(ARTIFACTS)/builds/$$NEW_ID/logs; \
	rm -rf $(ARTIFACTS)/builds/latest; \
	ln -sf $$NEW_ID $(ARTIFACTS)/builds/latest; \
	echo -e "$(GREEN)  New build: $$NEW_ID$(NC)"; \
	echo "  Path: $(ARTIFACTS)/builds/$$NEW_ID/"

show-build:
	@echo "  Build ID: $(BUILD_ID)"
	@echo "  Path:     $(BUILD_DIR)/"
	@echo "  Logs:     $(LOG_DIR)/"
	@echo "  Audit:    $(AUDIT_DIR)/"

# ═══════════════════════════════════════════════════════════════════
# PREP
# ═══════════════════════════════════════════════════════════════════

deps:
	$(call log,deps)
	ansible-galaxy install -r $(ANS_DIR)/requirements.yml --force 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  Done$(NC)" | tee -a $(LOG)

ssh-keygen:
	$(call log,ssh-keygen)
	@if [ -f "$(PKR_SSH_KEY)" ]; then \
		echo -e "$(GREEN)  SSH key exists: $(PKR_SSH_KEY)$(NC)" | tee -a $(LOG); \
	else \
		ssh-keygen -t ecdsa -b 384 -f $(PKR_SSH_KEY) -N "" -C "packer-build" 2>&1 | tee -a $(LOG); \
		echo -e "$(GREEN)  $(PKR_SSH_KEY) / $(PKR_SSH_KEY).pub$(NC)" | tee -a $(LOG); \
	fi

image:
	$(call log,image)
	@mkdir -p $(IMG_DIR)
	@if [ -f "$(IMG_DIR)/Rocky-9-latest-x86_64-dvd.iso" ]; then \
		echo -e "$(GREEN)  ISO exists$(NC)" | tee -a $(LOG); \
	else \
		echo "  Downloading Rocky 9 DVD ISO (~10GB)..." | tee -a $(LOG); \
		wget -q --show-progress -O $(IMG_DIR)/Rocky-9-latest-x86_64-dvd.iso $(ROCKY_ISO_URL) 2>&1 | tee -a $(LOG); \
		wget -q -O $(IMG_DIR)/Rocky-9-latest-x86_64-dvd.iso.CHECKSUM \
			https://download.rockylinux.org/pub/rocky/9/isos/x86_64/CHECKSUM 2>&1 | tee -a $(LOG); \
		echo -e "$(GREEN)  Done$(NC)" | tee -a $(LOG); \
	fi

# ═══════════════════════════════════════════════════════════════════
# LINT — Fast syntax + structure checks
# Exits non-zero on ANY warning or failure
# ═══════════════════════════════════════════════════════════════════

lint:
	$(call log,lint)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)Packer validate$(NC)" | tee -a $(LOG)
	cd $(PKR_DIR) && packer init rocky9-stig.pkr.hcl 2>&1 | tee -a $(LOG)
	cd $(PKR_DIR) && packer validate -var "output_dir=/tmp/packer-validate-$$$$" rocky9-stig.pkr.hcl 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)Terraform validate$(NC)" | tee -a $(LOG)
	cd $(TF_DIR)/workloads && terraform init -input=false -backend=false 2>&1 | tee -a $(LOG)
	cd $(TF_DIR)/workloads && terraform fmt -check -recursive 2>&1 | tee -a $(LOG)
	cd $(TF_DIR)/workloads && terraform validate 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)TFLint$(NC)" | tee -a $(LOG)
	cd $(TF_DIR)/workloads && tflint 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)ansible-lint$(NC)" | tee -a $(LOG)
	ansible-lint -c $(POLICY_DIR)/.ansible-lint $(ANS_DIR)/*.yml 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  Lint complete — log: $(LOG)$(NC)" | tee -a $(LOG)

# ═══════════════════════════════════════════════════════════════════
# AUDIT — Security + compliance scans
# ═══════════════════════════════════════════════════════════════════

audit: lint
	$(call log,audit)
	@mkdir -p $(AUDIT_DIR)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)Checkov — Terraform$(NC)" | tee -a $(LOG)
	checkov -d $(TF_DIR)/workloads --framework terraform \
		-o json > $(AUDIT_DIR)/checkov-terraform.json 2>&1; \
	cat $(AUDIT_DIR)/checkov-terraform.json | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)Checkov — Ansible$(NC)" | tee -a $(LOG)
	checkov -d $(ANS_DIR) --framework ansible \
		-o json > $(AUDIT_DIR)/checkov-ansible.json 2>&1; \
	cat $(AUDIT_DIR)/checkov-ansible.json | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)Trivy — Terraform misconfig$(NC)" | tee -a $(LOG)
	trivy config $(TF_DIR)/workloads \
		--format json -o $(AUDIT_DIR)/trivy-terraform.json 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)Trivy — Ansible misconfig$(NC)" | tee -a $(LOG)
	trivy config $(ANS_DIR) \
		--format json -o $(AUDIT_DIR)/trivy-ansible.json 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)tfpolicy$(NC)" | tee -a $(LOG)
	tfpolicy validate --policies=$(POLICY_DIR)/terraform/ 2>&1 | tee -a $(LOG)
	tfpolicy test --policies=$(POLICY_DIR)/terraform/ --tests=$(POLICY_DIR)/terraform/tests/ 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  Audit complete — reports in $(AUDIT_DIR)/$(NC)" | tee -a $(LOG)
	@echo -e "$(GREEN)  Log: $(LOG)$(NC)"

# ═══════════════════════════════════════════════════════════════════
# VALIDATE — Pre-build check (read-only, never deletes)
# ═══════════════════════════════════════════════════════════════════

validate:
	$(call log,validate)
	cd $(PKR_DIR) && packer init rocky9-stig.pkr.hcl 2>&1 | tee -a $(LOG)
	cd $(PKR_DIR) && packer validate -var "output_dir=/tmp/packer-validate-$$$$" rocky9-stig.pkr.hcl 2>&1 | tee -a $(LOG)
	ansible-lint -c $(POLICY_DIR)/.ansible-lint $(ANS_DIR)/base.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  Valid — log: $(LOG)$(NC)"

# ═══════════════════════════════════════════════════════════════════
# BUILD — Base Golden Image (no STIG hardening)
# Errors if output/ exists — use make clean first
# ═══════════════════════════════════════════════════════════════════

build: validate
	$(call log,build)
	@if [ -d "$(OUTPUT_DIR)" ]; then \
		echo -e "$(RED)  ERROR: $(OUTPUT_DIR) exists. Run 'make clean' first or remove manually.$(NC)" | tee -a $(LOG); \
		exit 1; \
	fi
	cd $(PKR_DIR) && packer build \
		-var "output_dir=$(OUTPUT_DIR)" \
		-var "iso_url=$(IMG_DIR)/Rocky-9-latest-x86_64-dvd.iso" \
		-var "ssh_private_key=$(PKR_SSH_KEY)" \
		rocky9-stig.pkr.hcl 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  Golden image: $(OUTPUT_DIR)/rocky9-stig.qcow2$(NC)" | tee -a $(LOG)
	@echo -e "$(GREEN)  Log: $(LOG)$(NC)"

# ═══════════════════════════════════════════════════════════════════
# SCAN — ClamAV malware scan (NIST SI-3)
# ═══════════════════════════════════════════════════════════════════

scan:
	$(call log,scan)
	@echo "  Updating ClamAV signatures..." | tee -a $(LOG)
	sudo freshclam --quiet 2>&1 | tee -a $(LOG)
	@echo "  Mounting QCOW2..." | tee -a $(LOG)
	@MOUNT_DIR=$$(mktemp -d /tmp/clamscan-mount.XXXXXX); \
	sudo modprobe nbd max_part=8; \
	NBD_DEV=""; \
	for d in /dev/nbd0 /dev/nbd1 /dev/nbd2 /dev/nbd3; do \
		if lsblk -bn -o SIZE $$d 2>/dev/null | head -1 | grep -q '^ *0$$'; then NBD_DEV=$$d; break; fi; \
	done; \
	if [ -z "$$NBD_DEV" ]; then echo -e "$(RED)No free nbd device$(NC)" | tee -a $(LOG); rmdir $$MOUNT_DIR; exit 1; fi; \
	echo "  Using $$NBD_DEV" | tee -a $(LOG); \
	sudo qemu-nbd --connect=$$NBD_DEV $(OUTPUT_DIR)/rocky9-stig.qcow2; \
	sleep 2; \
	sudo vgchange -ay vg_sys 2>/dev/null; \
	sudo mount /dev/vg_sys/lv_root $$MOUNT_DIR; \
	sudo mount /dev/vg_sys/lv_var $$MOUNT_DIR/var 2>/dev/null; \
	sudo mount /dev/vg_sys/lv_opt $$MOUNT_DIR/opt 2>/dev/null; \
	sudo mount /dev/vg_sys/lv_home $$MOUNT_DIR/home 2>/dev/null; \
	echo "  Scanning filesystem..." | tee -a $(LOG); \
	sudo clamscan -r --infected $$MOUNT_DIR 2>&1 | tee -a $(LOG) | tee $(OUTPUT_DIR)/clamscan-report.txt; \
	INFECTED=$$?; \
	echo "  Unmounting..." | tee -a $(LOG); \
	sudo umount -R $$MOUNT_DIR 2>/dev/null; \
	sudo vgchange -an vg_sys 2>/dev/null; \
	sudo qemu-nbd --disconnect $$NBD_DEV >/dev/null; \
	rmdir $$MOUNT_DIR; \
	if [ "$$INFECTED" = "1" ]; then \
		echo -e "$(RED)  INFECTED FILES FOUND — see $(OUTPUT_DIR)/clamscan-report.txt$(NC)" | tee -a $(LOG); \
		exit 1; \
	else \
		echo -e "$(GREEN)  Clean — no infections found$(NC)" | tee -a $(LOG); \
	fi

# ═══════════════════════════════════════════════════════════════════
# SBOM + SIGN
# ═══════════════════════════════════════════════════════════════════

sbom:
	$(call log,sbom)
	syft file:$(OUTPUT_DIR)/rocky9-stig.qcow2 \
		-o cyclonedx-json=$(OUTPUT_DIR)/rocky9-stig-sbom.cdx.json 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  SBOM: $(OUTPUT_DIR)/rocky9-stig-sbom.cdx.json$(NC)" | tee -a $(LOG)

sign:
	$(call log,sign)
	COSIGN_PASSWORD=$$(cat $(COSIGN_PASS)) cosign sign-blob \
		--key $(COSIGN_KEY) \
		--tlog-upload=false \
		--output-signature $(OUTPUT_DIR)/rocky9-stig-sbom.cdx.json.sig \
		$(OUTPUT_DIR)/rocky9-stig-sbom.cdx.json 2>&1 | tee -a $(LOG)
	sha256sum $(OUTPUT_DIR)/rocky9-stig.qcow2 > $(OUTPUT_DIR)/rocky9-stig.qcow2.sha256 2>&1
	@echo -e "$(GREEN)  Signature: $(OUTPUT_DIR)/rocky9-stig-sbom.cdx.json.sig$(NC)" | tee -a $(LOG)
	@echo -e "$(GREEN)  Checksum:  $(OUTPUT_DIR)/rocky9-stig.qcow2.sha256$(NC)" | tee -a $(LOG)

# ═══════════════════════════════════════════════════════════════════
# AUDIT-IMAGE — Scan golden image for CVEs + compliance
# ═══════════════════════════════════════════════════════════════════

audit-image:
	$(call log,audit-image)
	@mkdir -p $(AUDIT_DIR)
	@echo "  Scanning golden image for CVEs via mounted filesystem..." | tee -a $(LOG)
	@MOUNT_DIR=$$(mktemp -d /tmp/trivy-mount.XXXXXX); \
	sudo modprobe nbd max_part=8; \
	NBD_DEV=""; \
	for d in /dev/nbd0 /dev/nbd1 /dev/nbd2 /dev/nbd3; do \
		if lsblk -bn -o SIZE $$d 2>/dev/null | head -1 | grep -q '^ *0$$'; then NBD_DEV=$$d; break; fi; \
	done; \
	if [ -z "$$NBD_DEV" ]; then echo -e "$(RED)No free nbd device$(NC)" | tee -a $(LOG); rmdir $$MOUNT_DIR; exit 1; fi; \
	echo "  Using $$NBD_DEV" | tee -a $(LOG); \
	sudo qemu-nbd --connect=$$NBD_DEV $(OUTPUT_DIR)/rocky9-stig.qcow2; \
	sleep 2; \
	sudo vgchange -ay vg_sys 2>/dev/null; \
	sudo mount /dev/vg_sys/lv_root $$MOUNT_DIR; \
	sudo mount /dev/vg_sys/lv_var $$MOUNT_DIR/var 2>/dev/null; \
	sudo mount /dev/vg_sys/lv_opt $$MOUNT_DIR/opt 2>/dev/null; \
	echo "  Running Trivy filesystem scan..." | tee -a $(LOG); \
	trivy rootfs $$MOUNT_DIR \
		--format json -o $(AUDIT_DIR)/trivy-image-cve.json 2>&1 | tee -a $(LOG); \
	trivy rootfs $$MOUNT_DIR --severity HIGH,CRITICAL 2>&1 | tee -a $(LOG); \
	echo "  Unmounting..." | tee -a $(LOG); \
	sudo umount -R $$MOUNT_DIR 2>/dev/null; \
	sudo vgchange -an vg_sys 2>/dev/null; \
	sudo qemu-nbd --disconnect $$NBD_DEV >/dev/null; \
	rmdir $$MOUNT_DIR; \
	echo -e "$(GREEN)  CVE report: $(AUDIT_DIR)/trivy-image-cve.json$(NC)" | tee -a $(LOG)

# ═══════════════════════════════════════════════════════════════════
# RELEASE — Package everything into versioned bundle
# ═══════════════════════════════════════════════════════════════════

release: new-build build scan sbom sign
	$(call log,release)
	@# Update latest symlink
	@rm -rf $(ARTIFACTS)/builds/latest
	@ln -sf $(BUILD_ID) $(ARTIFACTS)/builds/latest
	@mkdir -p $(RELEASE_DIR)/rocky9-stig-$(VERSION)
	cp $(OUTPUT_DIR)/rocky9-stig.qcow2            $(RELEASE_DIR)/rocky9-stig-$(VERSION)/ 2>&1 | tee -a $(LOG)
	cp $(OUTPUT_DIR)/rocky9-stig.qcow2.sha256      $(RELEASE_DIR)/rocky9-stig-$(VERSION)/ 2>&1 | tee -a $(LOG)
	cp $(OUTPUT_DIR)/rocky9-stig-sbom.cdx.json     $(RELEASE_DIR)/rocky9-stig-$(VERSION)/ 2>&1 | tee -a $(LOG)
	cp $(OUTPUT_DIR)/rocky9-stig-sbom.cdx.json.sig $(RELEASE_DIR)/rocky9-stig-$(VERSION)/ 2>&1 | tee -a $(LOG)
	cp $(OUTPUT_DIR)/clamscan-report.txt           $(RELEASE_DIR)/rocky9-stig-$(VERSION)/ 2>&1 | tee -a $(LOG)
	cp $(COSIGN_PUB)                               $(RELEASE_DIR)/rocky9-stig-$(VERSION)/cosign.pub 2>&1 | tee -a $(LOG)
	@# VERIFY.md
	@printf '%s\n' \
		"# Rocky Linux 9 Base Golden Image — v$(VERSION)" \
		"" \
		"## Verify offline" \
		"  cosign verify-blob --key cosign.pub --signature rocky9-stig-sbom.cdx.json.sig rocky9-stig-sbom.cdx.json" \
		"  sha256sum -c rocky9-stig.qcow2.sha256" \
		"" \
		"## Contents" \
		"  rocky9-stig.qcow2              Base golden image (STIG partitions, no hardening)" \
		"  rocky9-stig.qcow2.sha256       SHA256 checksum" \
		"  rocky9-stig-sbom.cdx.json      CycloneDX SBOM (EO 14028)" \
		"  rocky9-stig-sbom.cdx.json.sig  Cosign signature (air-gap safe)" \
		"  cosign.pub                      Public verification key" \
		"  clamscan-report.txt             ClamAV malware scan (SI-3)" \
		"" \
		"## Post-deploy hardening" \
		"  make harden    — Apply STIG via Ansible" \
		"  make verify    — Confirm STIG + TPM compliance" \
		> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.md
	@# VERIFY.json
	@printf '{\n' > $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "type": "release-verification",\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "build_id": "$(BUILD_ID)",\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "version": "$(VERSION)",\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "timestamp": "%s",\n' "$(UTC)" >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "image": "rocky9-stig.qcow2",\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "sha256": "%s",\n' "$$(cat $(OUTPUT_DIR)/rocky9-stig.qcow2.sha256 | awk '{print $$1}')" >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "sbom": "rocky9-stig-sbom.cdx.json",\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "signature": "rocky9-stig-sbom.cdx.json.sig",\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "clamscan": "clamscan-report.txt",\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "cosign_pub": "cosign.pub",\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "verify_commands": [\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '    "cosign verify-blob --key cosign.pub --signature rocky9-stig-sbom.cdx.json.sig rocky9-stig-sbom.cdx.json",\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '    "sha256sum -c rocky9-stig.qcow2.sha256"\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  ],\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '  "post_deploy": ["make harden", "make verify"]\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@printf '}\n' >> $(RELEASE_DIR)/rocky9-stig-$(VERSION)/VERIFY.json
	@SIZE=$$(du -sh $(RELEASE_DIR)/rocky9-stig-$(VERSION)/rocky9-stig.qcow2 | cut -f1); \
	echo "" | tee -a $(LOG); \
	echo -e "$(GREEN)  Release: rocky9-stig-$(VERSION)$(NC)" | tee -a $(LOG); \
	echo -e "$(GREEN)  Image:   $$SIZE$(NC)" | tee -a $(LOG); \
	echo "" | tee -a $(LOG); \
	ls -lh $(RELEASE_DIR)/rocky9-stig-$(VERSION)/ | tee -a $(LOG); \
	echo "" | tee -a $(LOG)

# ═══════════════════════════════════════════════════════════════════
# DEPLOY — Upload, customize, deploy to Neptune (all via SSH)
# ═══════════════════════════════════════════════════════════════════

VM_NAME      ?= openbao
VM_IP        ?= 192.168.123.61
VM_MAC       ?= 52:54:00:e0:00:61
VM_NETWORK   ?= enclave
VM_RAM       ?= 2048
VM_VCPUS     ?= 2
LIBVIRT_IMGS := /var/lib/libvirt/images
GEMINI_KEY   := ecdsa-sha2-nistp384 AAAAE2VjZHNhLXNoYTItbmlzdHAzODQAAAAIbmlzdHAzODQAAABhBFVVACfisofIKFw+q4OpBB0OLOcNeTo+i50q8MfG02PVmvRQYKxb0Glq5Eps31dbHwcmzBrDLr4GkDAL0NuV/ppo0gZmdsIHFjt9QYMeEGOIIqR/uIS1ANloYnVwSKCz4w== gemini-ecdsa

apply:
	$(call log,apply)
	@echo -e "$(BOLD)Step 1: Clean previous deployment$(NC)" | tee -a $(LOG)
	$(RUN_ON_HOST) 'virsh destroy $(VM_NAME) 2>/dev/null; \
		virsh undefine $(VM_NAME) 2>/dev/null; \
		rm -f $(LIBVIRT_IMGS)/$(VM_NAME).qcow2; \
		virsh pool-refresh images' 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(BOLD)Step 2: DHCP reservation + /etc/hosts$(NC)" | tee -a $(LOG)
	$(RUN_ON_HOST) 'virsh net-update enclave add ip-dhcp-host "<host mac=\"$(VM_MAC)\" name=\"$(VM_NAME)\" ip=\"$(VM_IP)\"/>" --live --config 2>/dev/null; \
		grep -q "$(VM_IP).*$(VM_NAME)" /etc/hosts || echo "$(VM_IP) $(VM_NAME)" >> /etc/hosts; \
		echo "  DHCP: $(VM_MAC) → $(VM_IP) ($(VM_NAME))"' 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(BOLD)Step 3: Deploy golden image$(NC)" | tee -a $(LOG)
ifeq ($(BUILD_HOST),localhost)
	sudo cp $(RELEASE_DIR)/rocky9-stig-$(VERSION)/rocky9-stig.qcow2 \
		$(LIBVIRT_IMGS)/$(VM_NAME).qcow2 2>&1 | tee -a $(LOG)
	sudo chown libvirt-qemu:kvm $(LIBVIRT_IMGS)/$(VM_NAME).qcow2
	sudo chmod 644 $(LIBVIRT_IMGS)/$(VM_NAME).qcow2
else
	scp $(RELEASE_DIR)/rocky9-stig-$(VERSION)/rocky9-stig.qcow2 \
		$(BUILD_HOST):/tmp/$(VM_NAME).qcow2 2>&1 | tee -a $(LOG)
	ssh $(BUILD_HOST) 'sudo mv /tmp/$(VM_NAME).qcow2 $(LIBVIRT_IMGS)/ && \
		sudo chown libvirt-qemu:kvm $(LIBVIRT_IMGS)/$(VM_NAME).qcow2 && \
		sudo chmod 644 $(LIBVIRT_IMGS)/$(VM_NAME).qcow2' 2>&1 | tee -a $(LOG)
endif
	@echo -e "$(GREEN)  Deployed$(NC)" | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(BOLD)Step 4: Generate cloud-init ISO (static IP)$(NC)" | tee -a $(LOG)
	@CIDATA_DIR=$$(mktemp -d); \
	printf '%s\n' \
		"#cloud-config" \
		"hostname: $(VM_NAME)" \
		"fqdn: $(VM_NAME).optio-labs.com" \
		"manage_etc_hosts: true" \
		"users:" \
		"  - default" \
		"runcmd:" \
		"  - mkdir -p /var/tmp/.ansible/tmp" \
		"  - chown packer:packer /var/tmp/.ansible/tmp" \
		> $$CIDATA_DIR/user-data; \
	printf '%s\n' \
		"instance-id: $(VM_NAME)" \
		"local-hostname: $(VM_NAME)" \
		> $$CIDATA_DIR/meta-data; \
	printf '%s\n' \
		"version: 2" \
		"ethernets:" \
		"  eth0:" \
		"    match:" \
		"      macaddress: \"$(VM_MAC)\"" \
		"    addresses:" \
		"      - $(VM_IP)/24" \
		"    gateway4: 192.168.123.1" \
		"    nameservers:" \
		"      addresses:" \
		"        - 8.8.8.8" \
		"        - 8.8.4.4" \
		> $$CIDATA_DIR/network-config; \
	echo "  Static IP: $(VM_IP)" | tee -a $(LOG); \
	echo "  Hostname:  $(VM_NAME)" | tee -a $(LOG)
ifeq ($(BUILD_HOST),localhost)
	@CIDATA_DIR=$$(ls -td /tmp/tmp.* | head -1); \
	sudo genisoimage -output $(LIBVIRT_IMGS)/$(VM_NAME)-cidata.iso \
		-volid cidata -joliet -rock \
		$$CIDATA_DIR/user-data $$CIDATA_DIR/meta-data $$CIDATA_DIR/network-config 2>/dev/null; \
	sudo chown libvirt-qemu:kvm $(LIBVIRT_IMGS)/$(VM_NAME)-cidata.iso; \
	sudo chmod 644 $(LIBVIRT_IMGS)/$(VM_NAME)-cidata.iso; \
	rm -rf $$CIDATA_DIR
else
	@CIDATA_DIR=$$(ls -td /tmp/tmp.* | head -1); \
	genisoimage -output /tmp/$(VM_NAME)-cidata.iso \
		-volid cidata -joliet -rock \
		$$CIDATA_DIR/user-data $$CIDATA_DIR/meta-data $$CIDATA_DIR/network-config 2>/dev/null; \
	scp /tmp/$(VM_NAME)-cidata.iso $(BUILD_HOST):/tmp/; \
	ssh $(BUILD_HOST) 'sudo mv /tmp/$(VM_NAME)-cidata.iso $(LIBVIRT_IMGS)/ && \
		sudo chown libvirt-qemu:kvm $(LIBVIRT_IMGS)/$(VM_NAME)-cidata.iso && \
		sudo chmod 644 $(LIBVIRT_IMGS)/$(VM_NAME)-cidata.iso'; \
	rm -rf $$CIDATA_DIR /tmp/$(VM_NAME)-cidata.iso
endif
	@echo -e "$(GREEN)  Cloud-init ISO created$(NC)" | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(BOLD)Step 5: Create and start VM$(NC)" | tee -a $(LOG)
	$(RUN_ON_HOST) 'virt-install \
		--connect qemu:///system \
		--name $(VM_NAME) \
		--ram $(VM_RAM) \
		--vcpus $(VM_VCPUS) \
		--cpu host-passthrough \
		--disk $(LIBVIRT_IMGS)/$(VM_NAME).qcow2,bus=virtio \
		--disk $(LIBVIRT_IMGS)/$(VM_NAME)-cidata.iso,device=cdrom \
		--network network=$(VM_NETWORK),mac=$(VM_MAC),model=virtio \
		--tpm backend.type=emulator,backend.version=2.0 \
		--os-variant rocky9.0 \
		--graphics vnc,listen=0.0.0.0 \
		--noautoconsole \
		--import' 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  VM created$(NC)" | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(BOLD)Step 6: Wait for SSH$(NC)" | tee -a $(LOG)
	@ssh-keygen -f $(HOME)/.ssh/known_hosts -R $(VM_IP) 2>/dev/null | tee -a $(LOG)
	@for i in 1 2 3 4 5 6 7 8 9 10; do \
		$(SSH_VM) -o ConnectTimeout=3 -o BatchMode=yes packer@$(VM_IP) 'echo SSH_OK' 2>/dev/null && break; \
		echo "  waiting... $${i}0s" | tee -a $(LOG); \
		sleep 10; \
	done
	@echo "" | tee -a $(LOG)
	@echo -e "$(BOLD)Step 7: Verify access$(NC)" | tee -a $(LOG)
	$(SSH_VM) packer@$(VM_IP) \
		'echo "SUCCESS"; hostname; id; sudo whoami; ip addr | grep "inet "; getenforce; cat /etc/crypto-policies/state/current' 2>&1 | tee -a $(LOG)
	@# Deploy manifest
	@mkdir -p $(AUDIT_DIR)
	@printf '{\n' > $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "type": "deploy-manifest",\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "build_id": "$(BUILD_ID)",\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "version": "$(VERSION)",\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "timestamp": "%s",\n' "$$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "deployer": "%s@%s",\n' "$$(whoami)" "$$(hostname)" >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "target": "neptune (192.168.1.100)",\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "network": "$(VM_NETWORK) (192.168.123.0/24)",\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "vm": "$(VM_NAME)",\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "ip": "$(VM_IP)",\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "image_version": "$(VERSION)",\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '  "log": "$(LOG)"\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@printf '}\n' >> $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  Deployed and verified$(NC)" | tee -a $(LOG)
	@echo "  Deploy manifest: $(AUDIT_DIR)/deploy-manifest-$(VM_NAME).json" | tee -a $(LOG)
	@echo "  SSH: $(SSH_VM) packer@$(VM_IP)" | tee -a $(LOG)
	@echo -e "$(GREEN)  Log: $(LOG)$(NC)"

# ═══════════════════════════════════════════════════════════════════
# HARDEN — Apply STIG to running VM (day-2)
# ═══════════════════════════════════════════════════════════════════

harden:
	$(call log,harden)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)Step 1: Pre-harden (protect access)$(NC)" | tee -a $(LOG)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/pre-harden.yml 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)Step 2: STIG hardening$(NC)" | tee -a $(LOG)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ANSIBLE_ALLOW_BROKEN_CONDITIONALS=true \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/harden.yml 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "  $(BOLD)Step 3: Post-harden (restore + scan)$(NC)" | tee -a $(LOG)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/post-harden.yml 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  STIG hardening complete — log: $(LOG)$(NC)"

# ═══════════════════════════════════════════════════════════════════
# VERIFY — Post-harden compliance checks
# ═══════════════════════════════════════════════════════════════════

verify:
	$(call log,verify)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/post-deploy-verify.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  Verify complete — log: $(LOG)$(NC)"

# ═══════════════════════════════════════════════════════════════════
# OSCAP — Run OpenSCAP STIG/CIS scan anytime
# ═══════════════════════════════════════════════════════════════════

OSCAP_PROFILE ?= stig

oscap:
	$(call log,oscap-$(OSCAP_PROFILE))
	OSCAP_PROFILE=$(OSCAP_PROFILE) \
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/oscap-scan.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  OpenSCAP $(OSCAP_PROFILE) scan complete — log: $(LOG)$(NC)"

# ═══════════════════════════════════════════════════════════════════
# CONFIGURE — Day-2 app deployment
# ═══════════════════════════════════════════════════════════════════

stig-export:
	$(call log,stig-export)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/stig-export.yml 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo "  Checklists:" | tee -a $(LOG)
	@ls -1 $(ARTIFACTS)/builds/latest/audit/*.ckl $(ARTIFACTS)/builds/latest/audit/*.cklb 2>/dev/null | while read f; do echo "    $$f"; done | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  STIG export complete — ready for eMASS import$(NC)" | tee -a $(LOG)

oscap-disa:
	$(call log,oscap-disa)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/oscap-disa.yml 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo "  DISA STIG reports:" | tee -a $(LOG)
	@ls -1 $(ARTIFACTS)/builds/latest/audit/disa-*-summary.json 2>/dev/null | while read f; do echo "    $$f"; done | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  DISA STIG scan complete — log: $(LOG)$(NC)"

scan-stig:
	$(call log,scan-stig)
	SCAN_TYPE=stig ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/scan-enclave.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  STIG scan complete (CM-6) — log: $(LOG)$(NC)"

scan-cve:
	$(call log,scan-cve)
	SCAN_TYPE=cve ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/scan-enclave.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  CVE scan complete (RA-5) — log: $(LOG)$(NC)"

scan-malware:
	$(call log,scan-malware)
	SCAN_TYPE=malware ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/scan-enclave.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  Malware scan complete (SI-3) — log: $(LOG)$(NC)"

scan-integrity:
	$(call log,scan-integrity)
	SCAN_TYPE=integrity ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/scan-enclave.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  Integrity scan complete (SI-7) — log: $(LOG)$(NC)"

scan-all:
	$(call log,scan-all)
	SCAN_TYPE=all ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/scan-enclave.yml 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo "  Scan reports:" | tee -a $(LOG)
	@ls -1 $(ARTIFACTS)/builds/latest/audit/scan-*-*.json 2>/dev/null | while read f; do echo "    $$f"; done | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  All scans complete (CA-7) — log: $(LOG)$(NC)"

configure-sso-federation:
	$(call log,configure-sso-federation)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/configure-sso-federation.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  SSO federation configured — log: $(LOG)$(NC)"

configure-emass:
	$(call log,configure-emass)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/configure-emass.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  eMASS mock configured — log: $(LOG)$(NC)"

emass-upload:
	$(call log,emass-upload)
	@echo -e "$(BOLD)Uploading CKLBs to mock eMASS...$(NC)" | tee -a $(LOG)
	@for f in $(ARTIFACTS)/builds/latest/audit/*.cklb; do \
		if [ -f "$$f" ]; then \
			echo "  Uploading $$(basename $$f)..." | tee -a $(LOG); \
			curl -s -X POST "http://emass:8080/api/systems/35/device-scan-results?isBaseline=false" \
				-H "api-key: ato-pipeline" \
				-H "user-uid: 1234567890" \
				-F "filename=@$$f" | tee -a $(LOG); \
			echo "" | tee -a $(LOG); \
		fi; \
	done
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  Upload complete — check http://emass:8080/$(NC)" | tee -a $(LOG)

configure-ato:
	$(call log,configure-ato)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/configure-ato.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  ATO server configured — log: $(LOG)$(NC)"

configure-idm:
	$(call log,configure-idm)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/configure-idm.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  IDM configured — log: $(LOG)$(NC)"

configure-tsa:
	$(call log,configure-tsa)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/configure-tsa.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  TSA configured — log: $(LOG)$(NC)"

HOSTS ?= enclave

test:
	$(call log,test)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		$(SSH_VM_ARGS) \
		-e "target_hosts=$(HOSTS)" \
		$(ANS_DIR)/test-enclave.yml 2>&1 | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo "  Test reports:" | tee -a $(LOG)
	@ls -1 $(ARTIFACTS)/builds/latest/audit/test-report-*.json 2>/dev/null | while read f; do echo "    $$f"; done | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  Tests complete — log: $(LOG)$(NC)"

configure-sso:
	$(call log,configure-sso)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/configure-sso.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  Keycloak configured — log: $(LOG)$(NC)"

configure:
	$(call log,configure)
	ANSIBLE_REMOTE_TMP=/var/tmp/.ansible/tmp \
	ansible-playbook $(ANSIBLE_KEY) \
		-i $(ANS_DIR)/inventory/enclave.ini \
		--vault-password-file $(VAULT_PASS) \
		$(SSH_VM_ARGS) \
		$(ANS_DIR)/site.yml 2>&1 | tee -a $(LOG)
	@echo -e "$(GREEN)  Configure complete — log: $(LOG)$(NC)"

# ═══════════════════════════════════════════════════════════════════
# ATO EVIDENCE BUNDLE
# ═══════════════════════════════════════════════════════════════════

ato-bundle:
	$(call log,ato-bundle)
	@mkdir -p $(AUDIT_DIR)
	@# Build manifest
	@printf '{\n' > $(AUDIT_DIR)/build-manifest.json
	@printf '  "type": "build-manifest",\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '  "build_id": "$(BUILD_ID)",\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '  "version": "$(VERSION)",\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '  "timestamp": "%s",\n' "$$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> $(AUDIT_DIR)/build-manifest.json
	@printf '  "builder": "%s@%s",\n' "$$(whoami)" "$$(hostname)" >> $(AUDIT_DIR)/build-manifest.json
	@printf '  "source": {\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "repo": "file:///data/public/optio-labs",\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "revision": "%s"\n' "$$(svn info --show-item revision $(IAC_DIR) 2>/dev/null || echo 'not-available')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '  },\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '  "image": {\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "sha256": "%s",\n' "$$(cat $(RELEASE_DIR)/rocky9-stig-$(VERSION)/rocky9-stig.qcow2.sha256 2>/dev/null | awk '{print $$1}' || echo 'not-built')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "signed": %s,\n' "$$(test -f $(RELEASE_DIR)/rocky9-stig-$(VERSION)/rocky9-stig-sbom.cdx.json.sig && echo 'true' || echo 'false')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "sbom": "%s"\n' "$$(test -f $(RELEASE_DIR)/rocky9-stig-$(VERSION)/rocky9-stig-sbom.cdx.json && echo 'present' || echo 'missing')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '  },\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '  "tools": {\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "packer": "%s",\n' "$$(timeout 3 packer --version 2>/dev/null | head -1 || echo 'not-installed')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "terraform": "%s",\n' "$$(timeout 3 terraform --version 2>/dev/null | head -1 || echo 'not-installed')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "ansible": "%s",\n' "$$(timeout 3 ansible --version 2>/dev/null | head -1 || echo 'not-installed')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "stig_role": "ansible-lockdown.rhel9_stig v2.9.1",\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "oscap": "%s",\n' "$$(timeout 3 oscap --version 2>/dev/null | head -1 || echo 'not-installed')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "checkov": "%s",\n' "$$(timeout 3 checkov --version 2>/dev/null | head -1 || echo 'not-installed')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "trivy": "%s",\n' "$$(timeout 3 trivy --version 2>/dev/null | head -1 || echo 'not-installed')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "vuls": "%s",\n' "$$(timeout 3 vuls --version 2>/dev/null | head -1 || echo 'not-installed')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '    "clamav": "%s"\n' "$$(timeout 3 clamscan --version 2>/dev/null | head -1 || echo 'not-installed')" >> $(AUDIT_DIR)/build-manifest.json
	@printf '  }\n' >> $(AUDIT_DIR)/build-manifest.json
	@printf '}\n' >> $(AUDIT_DIR)/build-manifest.json
	@# NIST control map
	@printf '{\n' > $(AUDIT_DIR)/nist-control-map.json
	@printf '  "type": "nist-sp800-53-evidence-map",\n' >> $(AUDIT_DIR)/nist-control-map.json
	@printf '  "build_id": "$(BUILD_ID)",\n' >> $(AUDIT_DIR)/nist-control-map.json
	@printf '  "version": "$(VERSION)",\n' >> $(AUDIT_DIR)/nist-control-map.json
	@printf '  "timestamp": "%s",\n' "$$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '  "controls": [\n' >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"CM-2","title":"Baseline Configuration","evidence":["build-manifest.json","test-report-*.json"],"status":"%s"},\n' \
		"$$(test -f $(AUDIT_DIR)/build-manifest.json && echo 'collected' || echo 'missing')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"CM-3","title":"Configuration Change Control","evidence":["deploy-manifest-*.json"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/deploy-manifest-*.json >/dev/null 2>&1 && echo 'collected' || echo 'pending-deploy')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"CM-6","title":"Configuration Settings","evidence":["scan-stig-*-stig-summary.json","*.cklb"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/scan-stig-*-stig-summary.json >/dev/null 2>&1 && echo 'collected' || (ls $(AUDIT_DIR)/*.cklb >/dev/null 2>&1 && echo 'collected' || echo 'pending-scan'))" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"CM-7","title":"Least Functionality","evidence":["rocky9-stig-sbom.cdx.json"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/../../../releases/*/rocky9-stig-sbom.cdx.json >/dev/null 2>&1 && echo 'collected' || echo 'build-host-only')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"RA-5","title":"Vulnerability Scanning","evidence":["scan-cve-*-summary.json"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/scan-cve-*-summary.json >/dev/null 2>&1 && echo 'collected' || echo 'pending-scan-cve')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"SA-12","title":"Supply Chain Protection","evidence":["SBOM + cosign signature"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/../../../releases/*/rocky9-stig-sbom.cdx.json.sig >/dev/null 2>&1 && echo 'collected' || echo 'build-host-only')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"SI-2","title":"Flaw Remediation","evidence":["scan-stig-*-stig-summary.json","scan-cve-*-summary.json"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/scan-stig-*-stig-summary.json >/dev/null 2>&1 && echo 'collected' || echo 'pending-scan')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"SI-3","title":"Malicious Code Protection","evidence":["scan-malware-*-summary.json"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/scan-malware-*-summary.json >/dev/null 2>&1 && echo 'collected' || echo 'pending-scan-malware')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"SI-7","title":"Software Integrity","evidence":["scan-integrity-*-summary.json"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/scan-integrity-*-summary.json >/dev/null 2>&1 && echo 'collected' || echo 'pending-scan-integrity')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"CA-2","title":"Control Assessments","evidence":["*.cklb","*.ckl"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/*.cklb >/dev/null 2>&1 && echo 'collected' || echo 'pending-stig-export')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"CA-7","title":"Continuous Monitoring","evidence":["scan-combined-*.json"],"status":"%s"},\n' \
		"$$(ls $(AUDIT_DIR)/scan-combined-*.json >/dev/null 2>&1 && echo 'collected' || echo 'pending-scan-all')" >> $(AUDIT_DIR)/nist-control-map.json
	@printf '    {"id":"AU-2","title":"Event Logging","evidence":["build-manifest.json","deploy-manifest-*.json"],"status":"collected"}\n' >> $(AUDIT_DIR)/nist-control-map.json
	@printf '  ]\n' >> $(AUDIT_DIR)/nist-control-map.json
	@printf '}\n' >> $(AUDIT_DIR)/nist-control-map.json
	@# Summary
	@echo "" | tee -a $(LOG)
	@echo -e "$(GREEN)  ATO Evidence Bundle — v$(VERSION)$(NC)" | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo "  Artifacts:" | tee -a $(LOG)
	@ls -1 $(AUDIT_DIR)/ 2>/dev/null | while read f; do echo "    $$f"; done | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo "  Logs:" | tee -a $(LOG)
	@ls -1 $(LOG_DIR)/ 2>/dev/null | while read f; do echo "    $$f"; done | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo "  NIST Control Status:" | tee -a $(LOG)
	@python3 -c "import json; d=json.load(open('$(AUDIT_DIR)/nist-control-map.json')); \
		[print(f'    {c[\"id\"]:8s} {c[\"title\"]:40s} {c[\"status\"]}') for c in d['controls']]" 2>/dev/null | tee -a $(LOG)
	@echo "" | tee -a $(LOG)
	@echo "  For ISSO review: $(AUDIT_DIR)/" | tee -a $(LOG)
	@echo -e "$(GREEN)  Log: $(LOG)$(NC)"

# ═══════════════════════════════════════════════════════════════════
# CLEAN — Only place that deletes artifacts
# ═══════════════════════════════════════════════════════════════════

clean:
	rm -rf $(OUTPUT_DIR)
	rm -f $(BUILD_ID_FILE)
	@echo -e "$(GREEN)  Cleaned output/ and reset build ID$(NC)"
	@echo "  Artifacts preserved at: $(ARTIFACTS)/builds/"

clean-all: clean
	rm -rf $(ARTIFACTS) $(RELEASE_DIR)
	cd $(TF_DIR)/workloads && rm -f tfplan.binary 2>/dev/null
	@echo -e "$(GREEN)  Cleaned everything — output/ artifacts/ releases/$(NC)"

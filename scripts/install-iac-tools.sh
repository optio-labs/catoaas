#!/bin/bash
# ═══════════════════════════════════════════════════════════════════
# install-iac-tools.sh — Install IaC pipeline tools on Gemini
#
# Tools installed:
#   - Packer          (HashiCorp apt repo)
#   - Terraform       (HashiCorp apt repo)
#   - ansible-core    (venv at /opt/iac-venv)
#   - ansible-lint    (venv at /opt/iac-venv)
#   - checkov         (venv at /opt/iac-venv)
#   - Syft            (SBOM generator)
#   - Cosign          (air-gapped signing)
#   - TFLint          (Terraform linter)
#   - Trivy           (IaC + CVE scanner)
#   - tfpolicy        (must be pre-installed at /usr/bin/tfpolicy)
#
# Usage:
#   sudo bash install-iac-tools.sh
#
# ═══════════════════════════════════════════════════════════════════
set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[0;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m'

COSIGN_VERSION="v2.4.1"
TFLINT_VERSION="v0.55.1"
TRIVY_VERSION="0.58.2"
VENV_DIR="/opt/iac-venv"

echo ""
echo -e "${BOLD}═══════════════════════════════════════════════════════${NC}"
echo -e "${BOLD}  IaC Pipeline — Tool Install${NC}"
echo -e "${BOLD}═══════════════════════════════════════════════════════${NC}"
echo ""

# ── Preflight ─────────────────────────────────────────────────────

if [ "$(id -u)" != "0" ]; then
    echo -e "${RED}Run as root: sudo bash $0${NC}"
    exit 1
fi

REAL_USER="${SUDO_USER:-sancus}"

# ── Clean stale repo config on re-run ─────────────────────────────

rm -f /etc/apt/sources.list.d/hashicorp.list /usr/share/keyrings/hashicorp-archive-keyring.gpg 2>/dev/null || true

echo -e "${BOLD}1/9  HashiCorp APT repository${NC}"
wget -qO- https://apt.releases.hashicorp.com/gpg | \
    gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
# Pin to noble (24.04 LTS) — HashiCorp doesn't publish for newer Ubuntu yet
HASHI_CODENAME=$(lsb_release -cs)
case "$HASHI_CODENAME" in
    noble|jammy|focal) ;; # supported
    *) HASHI_CODENAME="noble" ;;
esac
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com ${HASHI_CODENAME} main" \
    > /etc/apt/sources.list.d/hashicorp.list
apt-get update -qq
echo -e "  ${GREEN}Done (using ${HASHI_CODENAME})${NC}"

echo ""
echo -e "${BOLD}2/9  Packer${NC}"
if command -v packer &>/dev/null; then
    echo -e "  ${GREEN}$(packer --version)${NC}"
else
    apt-get install -y -qq packer
    echo -e "  ${GREEN}$(packer --version)${NC}"
fi

echo ""
echo -e "${BOLD}3/9  Terraform${NC}"
if command -v terraform &>/dev/null; then
    echo -e "  ${GREEN}$(terraform --version | head -1)${NC}"
else
    apt-get install -y -qq terraform
    echo -e "  ${GREEN}$(terraform --version | head -1)${NC}"
fi

echo ""
echo -e "${BOLD}4/9  Ansible + ansible-lint + checkov (venv)${NC}"
apt-get install -y -qq python3-pip python3-venv python3-full 2>/dev/null || true
if [ ! -d "${VENV_DIR}" ]; then
    echo "  Creating venv at ${VENV_DIR}..."
    python3 -m venv "${VENV_DIR}"
    chown -R "${REAL_USER}:${REAL_USER}" "${VENV_DIR}"
fi
# Install/upgrade inside venv
sudo -u "$REAL_USER" "${VENV_DIR}/bin/pip" install --upgrade pip -q
sudo -u "$REAL_USER" "${VENV_DIR}/bin/pip" install ansible-core ansible-lint checkov -q
ANSIBLE_VER=$("${VENV_DIR}/bin/ansible" --version 2>/dev/null | head -1)
LINT_VER=$("${VENV_DIR}/bin/ansible-lint" --version 2>/dev/null | head -1)
CHECKOV_VER=$("${VENV_DIR}/bin/checkov" --version 2>/dev/null | head -1)
echo -e "  ${GREEN}${ANSIBLE_VER}${NC}"
echo -e "  ${GREEN}ansible-lint: ${LINT_VER}${NC}"
echo -e "  ${GREEN}checkov: ${CHECKOV_VER}${NC}"
# Symlink binaries so they're on PATH without activating venv
for bin in ansible ansible-playbook ansible-galaxy ansible-vault ansible-lint checkov; do
    ln -sf "${VENV_DIR}/bin/${bin}" "/usr/local/bin/${bin}"
done
echo -e "  ${GREEN}Symlinked to /usr/local/bin/${NC}"

echo ""
echo -e "${BOLD}5/9  TFLint${NC}"
if command -v tflint &>/dev/null; then
    echo -e "  ${GREEN}$(tflint --version 2>&1 | head -1)${NC}"
else
    curl -sSfL "https://github.com/terraform-linters/tflint/releases/download/${TFLINT_VERSION}/tflint_linux_amd64.zip" \
        -o /tmp/tflint.zip
    unzip -o /tmp/tflint.zip -d /usr/local/bin/ >/dev/null
    chmod +x /usr/local/bin/tflint
    rm -f /tmp/tflint.zip
    echo -e "  ${GREEN}$(tflint --version 2>&1 | head -1)${NC}"
fi

echo ""
echo -e "${BOLD}6/9  Trivy${NC}"
if command -v trivy &>/dev/null; then
    echo -e "  ${GREEN}$(trivy --version 2>&1 | head -1)${NC}"
else
    apt-get install -y -qq wget gnupg 2>/dev/null || true
    wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | \
        gpg --dearmor -o /usr/share/keyrings/trivy.gpg
    echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" \
        > /etc/apt/sources.list.d/trivy.list
    apt-get update -qq
    apt-get install -y -qq trivy
    echo -e "  ${GREEN}$(trivy --version 2>&1 | head -1)${NC}"
fi

echo ""
echo -e "${BOLD}7/9  Syft (SBOM generator)${NC}"
if command -v syft &>/dev/null; then
    echo -e "  ${GREEN}$(syft --version 2>&1)${NC}"
else
    curl -sSfL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sh -s -- -b /usr/local/bin
    echo -e "  ${GREEN}$(syft --version 2>&1)${NC}"
fi

echo ""
echo -e "${BOLD}8/9  Cosign (air-gapped signing)${NC}"
if command -v cosign &>/dev/null; then
    echo -e "  ${GREEN}$(cosign version 2>&1 | head -1)${NC}"
else
    curl -sSfL "https://github.com/sigstore/cosign/releases/download/${COSIGN_VERSION}/cosign-linux-amd64" \
        -o /usr/local/bin/cosign
    chmod +x /usr/local/bin/cosign
    echo -e "  ${GREEN}$(cosign version 2>&1 | head -1)${NC}"
fi

TFPOLICY_VERSION="0.4.0"

echo ""
echo -e "${BOLD}9/9  tfpolicy${NC}"
if command -v tfpolicy &>/dev/null; then
    echo -e "  ${GREEN}tfpolicy installed${NC}"
else
    curl -sSfL "https://releases.hashicorp.com/tfpolicy/${TFPOLICY_VERSION}/tfpolicy_${TFPOLICY_VERSION}_linux_amd64.zip" \
        -o /tmp/tfpolicy.zip
    unzip -o /tmp/tfpolicy.zip tfpolicy -d /usr/local/bin/ >/dev/null
    chmod +x /usr/local/bin/tfpolicy
    rm -f /tmp/tfpolicy.zip
    echo -e "  ${GREEN}tfpolicy ${TFPOLICY_VERSION}${NC}"
fi

# ── Generate cosign key pair if not present ───────────────────────

COSIGN_KEY_DIR="/home/${REAL_USER}/.config/cosign"
if [ ! -f "${COSIGN_KEY_DIR}/cosign.key" ]; then
    echo ""
    echo -e "${BOLD}Generating cosign key pair...${NC}"
    mkdir -p "${COSIGN_KEY_DIR}"
    chown "${REAL_USER}:${REAL_USER}" "${COSIGN_KEY_DIR}"
    chmod 700 "${COSIGN_KEY_DIR}"
    echo -e "${YELLOW}  You will be prompted for a password to protect the private key.${NC}"
    echo -e "${YELLOW}  Store this password securely — it's needed for signing.${NC}"
    sudo -u "$REAL_USER" bash -c "cd ${COSIGN_KEY_DIR} && cosign generate-key-pair"
    chmod 600 "${COSIGN_KEY_DIR}/cosign.key"
    echo -e "  ${GREEN}Keys at: ${COSIGN_KEY_DIR}/cosign.key / cosign.pub${NC}"
else
    echo ""
    echo -e "  ${GREEN}Cosign key pair exists: ${COSIGN_KEY_DIR}/${NC}"
fi

# ── Ansible Galaxy collections ────────────────────────────────────

echo ""
echo -e "${BOLD}Installing Ansible Galaxy requirements...${NC}"
REQUIREMENTS="/apps/sancus/optio-labs/infrastructure/optiolabs/iac/ansible/requirements.yml"
if [ -f "$REQUIREMENTS" ]; then
    sudo -u "$REAL_USER" ansible-galaxy install -r "$REQUIREMENTS" 2>&1 | tail -5
else
    echo -e "  ${YELLOW}No requirements.yml yet — will install after it's created${NC}"
fi

# ── Summary ───────────────────────────────────────────────────────

echo ""
echo -e "${BOLD}═══════════════════════════════════════════════════════${NC}"
echo -e "${BOLD}  Installed Tools${NC}"
echo -e "${BOLD}═══════════════════════════════════════════════════════${NC}"
echo ""
printf "  %-16s %s\n" "Packer" "$(packer --version 2>/dev/null || echo 'MISSING')"
printf "  %-16s %s\n" "Terraform" "$(terraform --version 2>/dev/null | head -1 || echo 'MISSING')"
printf "  %-16s %s\n" "Ansible" "$(ansible --version 2>/dev/null | head -1 || echo 'MISSING')"
printf "  %-16s %s\n" "ansible-lint" "$(ansible-lint --version 2>/dev/null | head -1 || echo 'MISSING')"
printf "  %-16s %s\n" "Checkov" "$(checkov --version 2>/dev/null | head -1 || echo 'MISSING')"
printf "  %-16s %s\n" "TFLint" "$(tflint --version 2>/dev/null | head -1 || echo 'MISSING')"
printf "  %-16s %s\n" "Trivy" "$(trivy --version 2>/dev/null | head -1 || echo 'MISSING')"
printf "  %-16s %s\n" "Syft" "$(syft --version 2>/dev/null || echo 'MISSING')"
printf "  %-16s %s\n" "Cosign" "$(cosign version 2>/dev/null | head -1 || echo 'MISSING')"
printf "  %-16s %s\n" "tfpolicy" "$(tfpolicy version 2>/dev/null | head -1 || echo 'manual install')"
echo ""
echo -e "  Venv:           ${VENV_DIR}"
echo -e "  Cosign keys:    /home/${REAL_USER}/.config/cosign/"
echo -e "  Ansible home:   /home/${REAL_USER}/.ansible/"
echo ""
echo -e "${GREEN}  Ready to build.${NC}"
echo ""

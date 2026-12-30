# Third-party software and notices

cATOaaS orchestrates independent upstream tools and may employ third-party templates, playbooks, packages, plugins, benchmark content and data feeds. The OptioLabs license applies only to material OptioLabs has the authority to license; it does not relicense these dependencies.

Initial dependency inventory from the Makefile (not an exhaustive notices list):

| Component group | Examples |
|---|---|
| Image, virtualization, configuration | Rocky Linux, Packer, QEMU, KVM, libvirt, cloud-init, Terraform, Ansible, Ansible Lockdown RHEL9 STIG role |
| Build and review | Ansible Lint, TFLint, Checkov, Trivy, tfpolicy |
| Scanning and evidence | ClamAV, Syft, Cosign, OpenSCAP, DISA STIG benchmark content, Vuls, AIDE |
| Lab services | OpenBao, FreeIPA, Keycloak, PostgreSQL, TPM tooling |

Before public release, enumerate actual versions and license identifiers from upstream source metadata, dependency lockfiles and SBOM; identify whether each component is merely invoked, bundled, modified, or redistributed. Include mandatory license texts, notices, source offers where applicable and attribution. Verify rights for benchmarks and mock API material. Review Packer and Terraform distribution and hosted/embedded-use terms especially before AWS delivery. Do not presume one license covers every version.

This file is a starting inventory, not legal clearance or proof of license compliance.

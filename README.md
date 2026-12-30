# catoaas
cATOaaS — Continuous Authorization to Operate as a Service 
OptioLabs LLC | Version 1: Makefile reference implementation | Lab-stage pre-release

Build once. Verify independently. Govern continuously.

cATOaaS is an evidence-driven engineering and continuous monitoring project for high-assurance infrastructure. It brings image creation, security hardening, deployment, scanning, verification and authorization evidence into a common workflow that DevSecOps, Operations, Information System Security Engineers (ISSEs), Information System Security Officers (ISSOs) and independent assessors can use within their assigned authority.

The objective is to make authorization evidence a product of engineering and operations, not a documentation exercise performed after the fact. A security team should be able to inspect or independently reproduce relevant evidence without requiring the original developer to be present.

<img width="1672" height="941" alt="OptioLabs cATOaaS Workflow Infographic" src="https://github.com/user-attachments/assets/1b5e6f88-3b84-472d-a155-9ef0346768b2" />


Unified execution. Distributed assurance. Separation of authority.
Release status
The Version 1 implementation is a Makefile-based lab reference, with an image version default of 1.4.0. It orchestrates established infrastructure, security and assessment tools. The current direction is:
Generation	Implementation	Status
V1	Makefile + Bash + Packer + Ansible + local/remote KVM/libvirt	Lab reference implementation
V2	Go-based ato-cli + structured execution and evidence contracts	In development
V3	AWS-hosted cATOaaS service, with governed workers and evidence APIs	Planned
This is an independent OptioLabs engineering initiative, not an approved ATO, cATO, certification, government-accredited service, or endorsement by any government agency or defense company. Test only in a disposable, authorized lab. No production readiness, complete STIG compliance or reduction in incident recovery time is asserted.
Architecture
```mermaid
flowchart TD
    A["Build base image: Packer / Rocky Linux 9"] --> B["Scan, SBOM, sign and package"]
    B --> C["Deploy to isolated KVM / libvirt lab"]
    D["Lint and IaC security review"] -.-> C
    C --> E["Pre-harden, apply STIG, post-harden"]
    E --> F["Verify and run smoke tests"]
    F --> G["Configure approved day-2 services"]
    G --> H["Repeat STIG, CVE, malware and integrity scans"]
    H --> I["Export checklists and assemble evidence"]
    I --> J["ISSE / ISSO / independent assessor review"]
    J -.-> K["Authorized change or remediation"]
    K -.-> H
    I --> L["Mock eMASS integration (lab only)"]
```
The arrows describe the intended operating sequence; they do not imply that the Makefile currently enforces every gate or automatically schedules the loop. Humans retain change, assessment and authorization authority. The base image is intentionally usable before post-deployment STIG hardening; it is not a hardened image just because its filename includes “stig.”
What Version 1 exposes
Function	Make targets	Tools / outputs
Prepare and build	deps, ssh-keygen, image, validate, build, release	Ansible Galaxy, Packer, Rocky Linux 9, QCOW2
Supply-chain checks	scan, sbom, sign, audit-image	ClamAV, Syft CycloneDX SBOM, Cosign SBOM signature, SHA-256 image checksum, Trivy rootfs
IaC review	lint, audit	Packer, Terraform validation, TFLint, Ansible Lint, Checkov, Trivy config, tfpolicy
Deploy and harden	apply, harden, verify	KVM/libvirt, cloud-init, emulated TPM 2.0, Ansible STIG role, post-deployment verification
Continuous monitoring	scan-stig, scan-cve, scan-malware, scan-integrity, scan-all	Intended STIG, Vuls, ClamAV and AIDE workflows; combined reports
Checklist evidence	oscap, oscap-disa, stig-export	OpenSCAP, DISA benchmark workflow, intended CKL/CKLB exports
Day-2 services	configure, configure-ato, configure-idm, configure-sso, configure-sso-federation, configure-tsa	OpenBao, evidence/repository server, FreeIPA, Keycloak/PostgreSQL, federation and TPM attestation tooling
Test and evidence	test, ato-bundle, show-build	Smoke-test reports, build/deploy manifests, evidence map and logs
eMASS lab integration	configure-emass, emass-upload	Mock API server and lab-only CKLB upload
The targets above are present in the reference Makefile. Their referenced playbooks and configuration determine actual scope and results. Review those files before use. The help text mentions audit-plan, but no implementation of that target is present in the reviewed reference; plan-based gating is pending.
Prerequisites
Provide a dedicated Linux build host with Bash, GNU Make, core utilities, Python 3, UUID generation, SSH/SCP, curl, wget, sudo, QEMU/NBD, LVM, KVM/libvirt, virt-install and genisoimage. Install the project-compatible versions of Packer, Terraform, Ansible, Ansible Lint, TFLint, Checkov, Trivy, tfpolicy, ClamAV, Syft and Cosign plus the guest-side scanners and their benchmark/data feeds. Validate versions and dependency licenses against your release manifest. The build requires sufficient disk space and memory for Rocky Linux 9 installation media, images and VMs.

A complete checkout must contain the referenced Packer templates and kickstart/configuration, Ansible playbooks and roles, Terraform workloads, policy definitions and a locally provisioned inventory. This documentation package is not a complete runnable distribution by itself.

Before executing:
- Configure an isolated libvirt network, DHCP/static addressing, DNS and a test inventory. Replace any site-specific settings in the Makefile and supporting files with your own sanitized values.
- Provide independently managed SSH keys and Cosign signing credentials; never commit private keys, passphrases or live inventories. Review trusted public keys. Verify the ISO checksum against a trusted publisher.
- Use an explicit disposable test asset, verify host identity, restrict management access and review each playbook's privileges and target scope.
- Run serially until dependency ordering and concurrency controls are hardened. Separate private lab evidence from public code.
Lab workflow
From the root of a complete, sanitized checkout, inspect make help and the Makefile first. The following is an operator sequence, not a single unattended install command.
make help
make deps
make ssh-keygen
make image
make lint
make audit
make -j1 release
make audit-image
make show-build
Review actual scanner output and release artifacts before deployment. The release target creates a build UUID and packages the base QCOW2, image checksum, SBOM, SBOM signature, public verification key, malware-scan report and verification metadata.

Destructive operation: the current make apply replaces an existing VM/domain and its disk. It also changes host networking/hosts settings. Never use it against an existing or valuable VM. Configure a unique disposable name, IP and MAC compatible with your isolated network, review the hardcoded defaults, and verify your target before running.
# Example shape only: set LAB_* variables to approved test values first.
# Do not run against an existing VM.
make apply BUILD_HOST=localhost VM_NAME="$LAB_VM_NAME" VM_IP="$LAB_VM_IP" VM_MAC="$LAB_VM_MAC" VM_NETWORK="$LAB_VM_NETWORK"
Run post-deploy targets only after reviewing the inventory; most current Ansible targets use the enclave inventory rather than a per-VM limit.
make harden
make verify
make oscap
make oscap-disa
make test
Deploy only the required day-2 service playbooks; test again after configuration. Refresh evidence on a review-approved schedule or after changes:
make scan-all
make stig-export
make ato-bundle
The mock eMASS workflow is optional. Configure the mock server only in the synthetic lab, replace its example endpoint and credentials with clearly isolated local configuration, and inspect the checklist payload before using emass-upload. Do not point it at any real eMASS system.
Evidence and accountability
Expected local output locations:
artifacts/
  .build-id
  builds/
    <build-uuid>/
      logs/
      audit/
        build-manifest.json
        deploy-manifest-<vm>.json
        nist-control-map.json
        scan-*.json
        test-report-*.json
        *.ckl / *.cklb
    latest -> <build-uuid>
releases/
  rocky9-stig-<version>/
    rocky9-stig.qcow2
    rocky9-stig.qcow2.sha256
    rocky9-stig-sbom.cdx.json
    rocky9-stig-sbom.cdx.json.sig
    cosign.pub
    clamscan-report.txt
    VERIFY.md
    VERIFY.json
The control map is an evidence inventory, not a determination of control satisfaction. File presence alone does not prove a scan succeeded or that a control is effective. The reference implementation includes provisional control mappings and must be reconciled to the applicable NIST catalog, assessment procedures, system boundary and authorization package. Review and preserve original evidence, failed tests and exceptions. The ISSO/ISSE and assessor retain independent review authority; only the designated authorizing official or delegated authority may make applicable authorization decisions.

The SBOM signature and image checksum are separate in Version 1. Verify both using trusted inputs; the checksum is not yet cryptographically bound to the signature by a signed release-wide manifest.

See [Evidence and assurance design](docs/EVIDENCE.md) and [roadmap](ROADMAP.md).
Known limitations
- The Makefile is lab orchestration, not a role-enforced audit CLI. Several recipes can mask failures through shell logging pipelines, so do not trust a success banner as an assessment conclusion.
- The deployment workflow is destructive, and privileged scanning/hardening requires isolation and explicit scope. Review the available playbooks; independent read-only operation is a roadmap goal.
- The release manifest and evidence files require stronger validation, signing and asset/run binding. Current scan targets are callable on demand, not a proven scheduler or autonomous remediation system.
- eMASS upload uses a mock API only. Production connectivity, authorization boundary, access control, validated data contracts, and approval workflow are not implemented here.
- V2 Go and V3 AWS are planned/in development, not released by this tag.
Contributing and security
Read [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md). Do not post live government/customer data, credentials, vulnerability reports for active systems, or restricted material in public issues.
License
The OptioLabs-authored work is proposed for distribution under the Business Source License 1.1 (BUSL-1.1), with an Additional Use Grant permitting internal production use and excluding specified competing commercial offerings. Each covered version transitions to the Mozilla Public License 2.0 after four years, as specified in LICENSE. The license text, including its version-specific scope and grant, governs; third-party works retain their own licenses. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Copyright (c) 2026 OptioLabs LLC.

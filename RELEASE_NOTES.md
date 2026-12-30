# cATOaaS v1.4.0-rc.1 — Makefile Reference Implementation

**Proposed GitHub pre-release · OptioLabs LLC · Version 1**

OptioLabs introduces cATOaaS (Continuous Authorization to Operate as a Service), an evidence-driven lifecycle for high-assurance infrastructure. Version 1 establishes a Makefile-based lab reference for building, deploying, hardening, verifying and repeatedly assessing Rocky Linux 9 virtual infrastructure.

**Build once. Verify independently. Govern continuously.**

## Highlights
- Separate a usable base image from post-deployment STIG hardening.
- Generate malware scan output, CycloneDX SBOM, Cosign SBOM signature, SHA-256 image checksum and versioned release metadata.
- Expose independent lint, IaC audit and image assessment targets.
- Define a local/remote KVM/libvirt test deployment with cloud-init and emulated TPM 2.0.
- Run STIG, CVE, malware and file-integrity collection, plus smoke-test and checklist-export workflows.
- Assemble UUID-linked audit evidence and a preliminary control map for review.
- Exercise a mock eMASS API workflow with synthetic checklist data.
- Prepare a transition from Makefile V1 to Go ato-cli V2 and an AWS service V3.

## Scope
This is a lab-stage, source-available pre-release proposal. Scans and checklist formats must be independently validated in the actual repository. The current Makefile does not implement full policy-enforced audit mode, approval authority, production eMASS integration, or autonomous operation. The reference is not an ATO/cATO authorization or a claim of production readiness.

Review the README's known limitations and the destructive deployment warning. Do not run against an existing or production VM. Only publish sanitized source and synthetic evidence.

## License
Proposed Business Source License 1.1, with internal production use permitted, a competing-commercial-offering restriction, and per-version transition to MPL 2.0 after four years. See LICENSE for the governing grant and terms.

## Next milestone
Port validated Makefile stages into Go while preserving the evidence and checkpoint contract; then evaluate AWS service architecture.

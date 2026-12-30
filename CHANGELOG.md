# Changelog

## v1.4.0-rc.1 — proposed initial public pre-release

Version 1 / Makefile reference; image version defaults to 1.4.0. The tag is a proposal and is not a claim that a release has already been published.

### Included in the current reference
- Base Rocky Linux 9 golden-image build separated from running-VM STIG hardening.
- Static analysis, image malware scan, SBOM generation, SBOM signing and image checksum.
- Local or remote lab deployment with cloud-init and emulated TPM.
- Post-deploy verification and enclave smoke-test target.
- STIG/CIS and DISA-directed scan workflows; CKL/CKLB export target.
- Repeatable STIG, CVE, malware and integrity scan targets and intended combined reports.
- Day-2 service configuration and SSO federation targets.
- Mock eMASS configuration/upload targets and evidence-bundle generation.

### Known limitations
- Lab-only; supporting playbooks/templates and their behavior must be validated before distribution.
- Failure handling, destructive apply, signer trust and asset/run evidence binding need hardening.
- Preliminary control map is not an assessment decision; live eMASS and role-enforced approval are not present.
- Go CLI and AWS solution are planned/in development, not part of this tag.

Future entries should identify specific changes, tests, source revision and migration impacts. Earlier private lab releases are not reconstructed here.

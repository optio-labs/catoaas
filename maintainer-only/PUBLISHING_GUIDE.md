# OptioLabs cATOaaS — private maintainer release checklist

**Do not commit this directory to the public repository.** The accompanying repository/ directory is a documentation staging package, not a runnable repository. This guide records findings from a static review of Makefile(3), not a security clearance, test report, or legal opinion.

## 1. Licensing decision

Chosen direction: Business Source License 1.1 (SPDX: BUSL-1.1), modeled on the business approach HashiCorp adopted in 2023, not its company-specific grant verbatim. The proposed LICENSE uses the standard BUSL text and fills the license parameters for OptioLabs.

- Licensor: OptioLabs LLC (confirm chain of ownership and legal spelling).
- Licensed Work: OptioLabs-authored V1 reference software and documentation for this tag only, not third-party dependencies.
- Additional Use Grant: broad production use, with internal organizational use explicitly allowed and commercial competing offerings based on the Licensed Work excluded. Ordinary internal-use consulting and interoperability are clarified. Confirm applicability to integrators, government contractors, resellers, paid support, hosted customer environments, future service variants and jurisdiction before release.
- Change Date: four years from first public distribution of each version under BUSL. If first publicly distributed on December 30, 2026, that version transitions on December 30, 2030. This is only an illustration; record the actual release date, and consider recording an exact calendar date in the tagged LICENSE.
- Change License: MPL-2.0. Each version changes independently. Older versions cannot be retroactively brought under more restrictive terms by changing a later tag. After transition, that specific version can be used under MPL 2.0; commercial competition cannot be blocked by the old BUSL grant for that version.
- BUSL is source-available, not OSI open source during the restricted period. It permits non-production use and other rights in the standard terms; production use must comply with the Additional Use Grant. It is not a blanket ban on commercial use or independent competition.

The LICENSE in repository/ is a proposed legal instrument, not a legal review. Verify patent and copyright rights, upstream license compatibility, trademarks, the public-disclosure implications of any pending patent application, and the proposed change-license transition with IP/licensing counsel. Do not modify the standard BUSL body. Establish written contribution terms before accepting external code. Do not present a public GitHub release as protecting trade secrets.

Official references:
- https://www.hashicorp.com/en/blog/hashicorp-adopts-business-source-license
- https://www.hashicorp.com/en/bsl
- https://mariadb.com/bsl11/
- https://spdx.org/licenses/BUSL-1.1.html
- https://www.mozilla.org/en-US/MPL/2.0/
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository

## 2. Public-disclosure blockers

The 942-line Makefile has public-release-sensitive lab configuration. The following refers to source patterns/line numbers in the supplied Makefile, without reproducing the specific lab values. Remove/parameterize actual values in the source and supporting files, not merely in the documentation.

| Priority | Where | Action before public release |
|---|---|---|
| Blocker | lines 44–63, 461–468, 505–525, 588–595 | Remove hardcoded lab host/user, IP/MAC defaults, public SSH key association, private DNS/FQDN/network/topology, public resolver choices and site-specific manifest data. Use clearly synthetic examples and operator-provided settings. Public keys are not private credentials, but may expose environment identity. |
| Blocker | 763–778 | Parameterize mock eMASS endpoint, system ID, API key and user identifier; use dummy fixtures only. Never publish any live values or raw checklist data. Verify that mock credentials are not reused; rotate any real credential that may have been exposed. |
| Blocker | All source, history and artifacts | Scan tracked/untracked files, full SVN/Git history, logs, playbooks, inventories, vaults, kickstarts, disk images, cloud-init, assessment artifacts and test data for secrets, PII/CUI, government/customer information, export restrictions and proprietary code. Obtain authorized release review. |
| Blocker | dependencies | Verify redistribution rights for actual code, plugins, benchmark content, role versions and packages. Complete the third-party notices inventory. HashiCorp tools have version-specific licensing; invoking a tool does not automatically grant redistribution/managed-service rights. |
| High | 470–604 | Split destructive replacement from fresh deployment. Add explicit target validation, backups/rollback and confirmation; bind VNC to a restricted management interface; avoid removing known-host trust without independently verifying the replacement identity; avoid unsafe temporary-directory selection. Ensure DHCP changes use the intended network. |
| High | 11, 219–395, 470–922 | Add robust pipeline exit-status handling; classify scanner findings and execution errors, validate cleanup. Check failed builds, invalid reports, missing evidence, scan error, SSH timeout, and HTTP status; never report false success. |
| High | 306–395 | Use isolated, read-only mounting/scanning and guaranteed cleanup; account for all expected filesystems and verify image coverage. Validate an appropriate SBOM scan of installed packages, not merely a blob. |
| High | 351–453 and 849–922 | Sign a canonical release manifest binding all artifact digests to a trusted signer; verify before deployment. Do not treat a bundled untrusted public key alone as a root of trust. Use correct Git provenance after migration from SVN; generate JSON with a serializer. |
| High | 605–842 | Review actual playbooks (not supplied), target selection and privilege. Do not claim read-only assurance until proven. Restrict eMASS uploader to approved mock endpoint; validate HTTP errors, no-files and response semantics. |
| High | 849–922 | Bind evidence to build, release and asset; replace file-presence status inference with validated evidence and independent assessment state. Correct legacy SA-12 mapping, unconditional AU-2 “collected,” and any incorrect artifact paths; record tool/benchmark revisions, failure/staleness and coverage. |
| Medium | header and help | Reconcile header v1.3.0 with VERSION default 1.4.0; correct audit-image help to describe the actual Trivy rootfs recipe; remove or implement missing audit-plan; add missing phony targets and make release sequencing safe for parallel make. |

A source-only pre-release can document known engineering limitations, but the disclosure/ownership/secret blockers must be cleared before publication. Reviewers should be able to distinguish “included orchestration target” from “tested end-to-end capability.”

If any secret was already published, revoke/rotate it; removing a file or changing visibility alone does not erase copies or history. See https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository.

## 3. Repository and release

Suggested repository slug: catoaas (choose the actual organization and repository yourself).

Suggested description:
"Continuous authorization evidence, infrastructure hardening, and security monitoring for high-assurance systems. V1 Makefile; V2 Go; V3 AWS."

Suggested topics: rmf, continuous-authorization, compliance-as-code, devsecops, stig, openscap, ansible, infrastructure-as-code, evidence, cybersecurity.

1. Create or stage a **private** GitHub repository. Inspect and sanitize the *complete* source tree. Start from a clean sanitized export rather than importing unreviewed historical commits.
2. Copy only the files within repository/ into the intended source tree; never copy maintainer-only/. Check existing .gitignore and license notices before merging. Do not overwrite separately licensed files.
3. Add complete sanitized Makefile, Packer templates, Ansible playbooks, Terraform and policies, configuration examples, dependencies/lockfiles, and any explicitly cleared synthetic fixtures. Rename Makefile(3) to Makefile after cleanup. Review paths referenced by every advertised target.
4. Confirm the proposed tag v1.4.0-rc.1 (image VERSION default remains 1.4.0), publication date, scope and approved legal text. In README and release notes replace “proposed” wording with accurate release status only when accepted. Keep pre-release label and limitations. If you choose a different tag, update LICENSE, CHANGELOG and RELEASE_NOTES consistently.
5. Perform serial lab tests: success and failure of each stage, clean recovery, scanner false-success checks, asset targeting, manifest signature verification, synthetic CKL/CKLB, mock upload error tests and independent review. Record results privately. No claims beyond evidence.
6. Stage selectively and review diffs/file lists. Never commit a whole unknown tree. Enable secret scanning/push protection where available, repository branch protection/rules and private vulnerability reporting. Verify settings in GitHub before relying on them. Review who can publish releases.
7. Once the reviewed repository exists, commit the approved tracked files, create an annotated tag, push the reviewed commit and tag to the verified remote, then draft a GitHub release. Use RELEASE_NOTES.md as its body and mark as a pre-release. Prefer signed commits/tags where your approved signing policy supports them.
8. Do not attach live QCOW2 images or actual audit bundles. Publish checksums/signatures only for approved distributables with verified provenance; provide sanitized/synthetic examples instead. Publish only after internal release approval and final GitHub visibility confirmation.

Example commands after reviewing the staged content, confirming the intended remote, and ensuring no uncommitted changes are accidentally included:

```bash
git status --short
git remote -v
git diff --cached --stat
git diff --cached
git ls-files
# Commit only the approved staged files.
git commit -m "Prepare cATOaaS Makefile reference pre-release"
git tag -a v1.4.0-rc.1 -m "cATOaaS V1 Makefile lab pre-release"
# Only after review and confirmation that origin is the intended repo:
git push origin HEAD
git push origin v1.4.0-rc.1
```

If history contains sensitive data, do not push it. Review with the repository owner before any history rewrite. .gitignore does not remove tracked files or history. No publishing, tag creation or git push was performed in preparing this package.

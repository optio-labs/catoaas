# Engineering roadmap

No dates or delivery guarantees are implied. Promotion depends on testable exit criteria.

## V1 — Makefile reference implementation

Current lab scope: establish a repeatable Rocky Linux 9 base-image, release, deploy, harden, verify, configure, recurring scan and evidence-export workflow; exercise a synthetic eMASS handoff.

Before stable release:
- Fail closed on execution failures; distinguish scan findings, tool errors and successful scans.
- Protect deployment, image access, scope, secret handling and recovery. Require explicit replacement approval.
- Pin inputs and tool versions; prove complete SBOM coverage; sign a release-wide digest manifest using a trusted key.
- Record asset/run-specific evidence; validate content, scope and freshness; retain failed and superseded results.
- Verify checklist exports and mock API responses; test offline validation and controlled recovery.
- Add reproducible fixtures, independent review and documented negative tests.

## V2 — Go ato-cli

Build in parallel with V1, preserving a shared behavioral specification. Port one validated stage at a time, comparing outcomes on equivalent fixtures.

Planned capabilities:
- Typed configuration, stage results, explicit exit semantics and structured logs.
- Policy gates, versioned evidence and authenticated role-scoped checkpoints.
- Read-only audit mode and independent verification without deployment credentials.
- Signed release and evidence manifests, artifact validation and offline evidence handling.
- Safe apply/replace separation, target authorization, idempotence checks, rollback or approved recovery.
- Integration adapters for authorized artifact repositories and assessment systems.

Exit criteria: demonstrate positive and negative path parity, no privilege crossover, reproducible evidence verification, traceable approval/rejection, and a controlled lab incident exercise.

## V3 — AWS service implementation

Planned only; no AWS account, deployment, production integration or compliance certification is implied.

Candidate architecture: API and identity plane, isolated execution workers, a versioned evidence store with access and retention controls, signing/key custody, workflow orchestration, observability and controlled export. Evaluate AWS IAM, KMS, S3, workflow, compute and audit services against the actual trust boundaries and regulatory requirements. Preserve portable and disconnected operation where needed; avoid making cloud connectivity a prerequisite to field verification.

Demonstrate least privilege, tenant isolation, evidence lineage, backup/restore, approved execution and review criteria before pilot use. Obtain required organizational and system authorization before handling real mission data.

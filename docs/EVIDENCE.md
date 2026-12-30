# Evidence and assurance design

cATOaaS separates producing evidence, assessing controls, accepting changes and authorizing operation. The Version 1 Makefile creates a preliminary evidence trail; the stronger checkpoint contract below is the intended direction for Go and AWS, not a claim of enforcement today.

| Checkpoint | Producer | Independent review | Evidence candidates |
|---|---|---|---|
| Source and baseline | DevSecOps | ISSE / ISSO | Revision, inputs, validation, tool versions |
| Release | DevSecOps | ISSE / assessor | Hashes, SBOM, signature, malware and CVE reports |
| Deployment | Operations | ISSE | Asset identity, configuration, change approval, deploy manifest |
| Hardening | Engineering | ISSE / ISSO | STIG benchmark and results, exceptions |
| Assessment | Authorized verifier | Independent assessor | Re-test, checklist and recorded scope |
| Continuous monitoring | Operations / authorized collectors | ISSO / assessor | Fresh, asset-bound STIG, CVE, malware and integrity results |
| Remediation and recovery | Engineering / Operations | ISSE / ISSO / assessor | Change, validation, rescan, exceptions, restoration decision |

The CISA credential is a professional qualification, not a grant of system or assessment authority. Reviewers' authority derives from their assigned role and approved scope. Record approval, rejection, hold, and exception independently; no software-generated artifact confers an ATO or cATO.

## Proposed durable checkpoint record

Use a schema-versioned canonical JSON record with:

- unique build, release, asset, execution and checkpoint IDs;
- source revision, policy revision, benchmark ID/version, tool version, start/end UTC;
- exact target scope, artifact digests, trusted signer or collector identity;
- execution status and findings separately (including errors, incomplete scans and skipped coverage);
- evidence integrity, provenance and freshness states separately from assessment status;
- referenced change, assessment procedure/objective, exception/POA&M and remediation records;
- reviewer identity, decision, time, rationale and cryptographic binding to the reviewed record;
- retention and access controls, including handling reviewable evidence in disconnected environments.

Never replace a failed or superseded record with a successful result. Append and link subsequent records. Treat evidence from the field as untrusted until validated; reconcile offline records on an authorized channel.

## Mapping and export

The current `nist-control-map.json` includes preliminary CM, RA, SI, CA and AU mappings. Reconcile these to the applicable SP 800-53 revision, SP 800-53A assessment objectives, system security plan, and organization-specific baseline; SA-12 is a legacy identifier incorporated into the SR family in Revision 5. Do not mark controls satisfied based solely on evidence presence.

CKL/CKLB export and the mock eMASS adapter are intended to simplify the evidence handoff. The actual receiving organization's approved formats, identifiers, privileges, classification handling and procedures govern production export. No live eMASS integration is claimed.

References:
- [NIST SP 800-53 Rev. 5](https://csrc.nist.gov/pubs/sp/800/53/r5/upd1/final)
- [NIST SP 800-53A Rev. 5](https://csrc.nist.gov/pubs/sp/800/53/a/r5/final)
- [DISA STIGs](https://public.cyber.mil/stigs/)

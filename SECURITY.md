# Security policy

This is a lab-stage security engineering project. Only test systems you own or are explicitly authorized to assess. Do not test production or government systems using this project without the relevant authorization.

## Reporting

Use this repository's private vulnerability reporting feature (Security tab → Report a vulnerability) when enabled by the maintainer. If it is unavailable, request a private contact channel through the repository's owner without describing the vulnerability publicly.

Include affected revision/tag, lab-only reproduction steps, expected/observed behavior, impact, relevant sanitized logs, and any proposed fix. Do not attach secret material, live assessment artifacts, customer information, CUI, classified or export-restricted information. Coordinate disclosure with OptioLabs; no response-time SLA is promised.

## Supported versions

The initial Makefile pre-release is the current development reference, with best-effort triage. There is no production support or security certification claim.

## Operating precautions

Treat build/scan/deploy credentials as privileged. Verify source and dependency integrity, use disposable isolated builds, restrict access to test hosts and signing keys, and independently validate all evidence. Do not publish real evidence packages or deploy images containing private material.

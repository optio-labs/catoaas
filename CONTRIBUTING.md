# Contributing

Feedback on the reference workflow, evidence model and interoperability is welcome.

1. Use a sanitized lab fixture and read the README and SECURITY policy.
2. For ordinary bugs, include the exact revision, relevant tool versions, expected result, observed result and redacted reproduction. Report security vulnerabilities privately.
3. Discuss larger design changes through an issue before implementation.
4. Keep changes small and testable. Add negative-path coverage (tool failure, rejected gate, stale/missing evidence) and update target/help documentation.
5. Keep generated VMs, credentials, internal inventories and real audit artifacts out of commits.
6. Do not submit material you do not have the right to contribute. Preserve third-party copyright, license and attribution notices.

The proposed BUSL-1.1 model governs the OptioLabs-authored work. Before accepting code contributions, OptioLabs will establish contribution terms and confirm the contributor has the necessary rights, including any rights needed to implement the defined license transition. Do not assume a pull request grants OptioLabs any additional relicensing rights.

The Go implementation must maintain behavioral parity with validated Version 1 stages; avoid copying known failure-handling or destructive-operation weaknesses.

# Contributing to network-troubleshoot-skill

Update [`skills/network-troubleshoot/SKILL.md`](skills/network-troubleshoot/SKILL.md) when changing the main workflow. Keep it self-contained so an agent can use it from its installed skill directory. Put detailed platform examples in the [reference guide](docs/TROUBLESHOOTING_GUIDE.md) and ground behavior in the relevant tool's documentation.

For a new installer target, add the supported skill or instruction-file path to both installers and list it in both READMEs. For compatibility adapters, keep the common workflow in [`adapters/generic/network-troubleshoot.md`](adapters/generic/network-troubleshoot.md) aligned with the other adapter files. Keep platform-specific metadata, such as rule frontmatter, with its adapter.

Before submitting a PR, verify the following:

- Default probes are read-only, scoped to the affected target, and produce redacted summaries.
- Example fixes keep changes scoped and reversible, preserve TLS verification, and account for the client's version and execution context.
- `bash scripts/check-ref-validation.sh` passes. It pins the 13 ref values `install.sh` must refuse (dot segments, structural URL damage, encoding, and URL syntax) plus three that must install.
- `bash scripts/check-adapters.sh` passes. If the install flow changes, run the installer smoke tests and verify the expected destination for the changed target.
- The English and Chinese READMEs describe the same supported behavior.

---
alwaysApply: false
description: Network troubleshooting — systematic diagnosis and resolution for connectivity, DNS, proxy, SSL, HTTP errors
globs:
---

# Network troubleshooting

Use this workflow when the user reports timeouts, connection or name-resolution failures, proxy or certificate errors, or registry and remote access problems.

1. **Start with the failing process.** Capture the command, error category, target, and timing from the same machine, shell, container, or remote context. Use the original target and a read-only probe. Set a connection and total deadline. Keep exit status, HTTP status, and proxy CONNECT status separate.
2. **Keep diagnostics private.** Return redacted summaries. Check whether settings exist without printing values. Do not collect raw environment dumps, command lines, config files, headers, cookies, URLs with credentials, or trace logs in agent output.
3. **Localize the failure.** Check the resolver the process actually uses and the relevant A/AAAA results. Compare configured proxy paths only when allowed and account for `NO_PROXY`. Check certificate validity, hostname, and the client's trust store. An ICMP failure or a successful request to a different service is weak evidence.
4. **Match the fix to the client.** Check the actual package registry, Git transport, or Docker context. Keep lockfiles intact. Use the approved CA bundle or repair the certificate chain. Keep TLS verification enabled. Propose the smallest scoped fix and obtain approval before changing settings, installing packages, pulling images, or replaying a state-changing request.
5. **Verify in the original context.** Repeat a safe equivalent check or the approved original operation. Report the observed result, remaining uncertainty, and any rollback steps.

See the [Agent Skill and platform guide](https://github.com/CacinieP/network-troubleshoot-skill#readme) for commands and platform-specific details.

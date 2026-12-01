# Network Troubleshooting Patterns from Coding Agent Interactions

These examples come from 616 coding agent sessions, including 38 flagged as network-related. They describe one sample of agent interactions. Use the examples to form hypotheses for a specific failure.

## Data sources

| Agent | Sessions | Flagged as network-related |
| --- | --- | --- |
| Claude Code | 577 | 34 |
| KimiCode | 25 | 3 |
| Codex | 11 | 1 |
| Cursor | 3 | 0 |

## Pattern 1: Proxy Configuration Cascade

**Observed in** `cc-547`, `cc-529`, `cc-248`, `cc-142`.

Agents checked the proxy listener, environment, and tool-specific settings. Start from the failing process and check which settings it actually uses. If both routes are authorized, compare the same target with and without the application's proxy, and confirm that `NO_PROXY` did not invalidate the comparison. Summarize whether settings are present without printing their values. [curl proxy settings](https://everything.curl.dev/usingcurl/proxies/env.html)

## Pattern 2: VPN/Proxy App Not Running

**Observed in** `cc-553`, `cc-517`, `cc-386`, `cc-255`.

An expected local proxy was unavailable. Check the listener from the failing process's network context and confirm that it speaks the configured protocol. If the proxy app or service is stopped, verify its availability after the authorized restart and then retry the original read-only operation.

## Pattern 3: DNS Resolution Failures

**Observed in** `cc-546`, `cc-404`, `cc-168`, `cc-309`.

`EAI_AGAIN` or `ENOTFOUND` led to a comparison between resolvers. Compare the failing client's lookup with the configured resolver, and distinguish a missing name, a missing record type, a DNS server failure, and a timeout. When a VPN or proxy is involved, check whether it supplies a scoped resolver or performs the lookup itself. Keep private names on the approved resolver. [systemd-resolved interfaces](https://www.freedesktop.org/software/systemd/man/latest/systemd-resolved.service.html) · [DNS response classes](https://www.rfc-editor.org/rfc/rfc9520.html#section-2)

## Pattern 4: npm/pip Registry Timeouts

**Observed in** `cc-422`, `cc-293`, `cc-242`, `cc-212`.

The package install timed out and agents investigated registry and proxy settings. Identify the effective registry for the failing package and scope. Separate basic registry reachability from package availability, authentication, and artifact downloads. Consider a registry change only after confirming a source problem and checking that an approved registry has the expected package and provenance. [npm configuration](https://docs.npmjs.com/cli/v11/using-npm/config/) · [pip configuration](https://pip.pypa.io/en/stable/topics/configuration/)

## Pattern 5: TLS Certificate Chain Issues

**Observed in** `cc-541`, `cc-322`, `cc-206`.

Certificate validation errors led agents to inspect the peer's certificate chain. Verify which peer presented the chain and which trust store the failing client uses. A missing intermediate calls for a server-side fix. A known enterprise TLS inspection CA can be added through the client's supported mechanism after verifying its provenance. Keep TLS verification enabled. [curl certificate verification](https://curl.se/docs/sslcerts.html) · [OpenSSL s_client](https://docs.openssl.org/3.6/man1/openssl-s_client/)

## Pattern 6: Firewall/Port Blocking

**Observed in** `cc-289`, `cc-279`, `cc-228`.

One port failed while another was reachable. Compare the failing port from the same environment, check the expected service listener, and obtain routing or firewall evidence before assigning a cause. A refusal can also come from a service bound to the wrong interface or an inactive listener.

## Pattern 7: Git Remote Access Failure

**Observed in** `cc-250`, `cc-241`, `cc-143`.

Git reported `unable to access` and curl results differed by network path. Establish whether the remote uses HTTPS or SSH. Check authorized read access to that remote with `git ls-remote` and keep raw output private. For HTTPS, compare the applicable Git config and environment settings before proposing a repository- or URL-scoped proxy change. Authentication, branch policy, or write access can still account for a push failure after a read succeeds. [Git proxy configuration](https://git-scm.com/docs/git-config#Documentation/git-config.txt-httpproxy) · [git ls-remote](https://git-scm.com/docs/git-ls-remote)

## Pattern 8: Docker Registry Access

**Observed in** `cc-166`, `cc-154`.

Image pulls failed from the selected daemon. Identify whether the failing request runs in Docker Desktop, a local or remote Engine, or a separate builder. Check proxy and CA settings in the process that actually reaches the registry. Historical mirror configurations are snapshots of those sessions. Verify current availability, provenance, and authorization before using a mirror. Restarting the daemon may interrupt running workloads, and pulling an image changes local cache state. [Docker Engine daemon proxy](https://docs.docker.com/engine/daemon/proxy/) · [Docker Desktop proxy settings](https://docs.docker.com/desktop/settings-and-maintenance/settings/#proxies)

## Pattern 9: Proxy Layer Mismatch (Application Internal)

**Observed in** a Google Antigravity troubleshooting session on 2026-06-04.

The UI and sign-in worked while backend API calls failed, with `context deadline exceeded` and an IPv6 connect error in the logs. Process environment and Chromium proxy changes did not resolve the reported case. Using the configured TUN path resolved it in that environment. Treat these signals as a reason to compare the UI and backend paths. They also occur with routing, connectivity, and TLS failures.

| Layer | What to verify |
| --- | --- |
| OS or app proxy | Which process reads this configuration and which URLs it applies to |
| Process environment | Which settings the failing process inherited, which schemes it supports, and what its bypass list matches |
| gRPC | Client implementation, channel options, and whether it supports HTTP CONNECT through the configured proxy |
| TUN | Matched routes, address-family coverage, DNS behavior, and exclusions |

Start with the narrowest client or process setting that addresses the diagnosed issue. Use an approved TUN configuration when needed and account for its effect on the rest of the host. [gRPC-Go proxy support](https://github.com/grpc/grpc-go/blob/master/Documentation/proxy.md) · [gRPC C-core proxy support](https://grpc.github.io/grpc/core/md_doc_core_default_http_proxy_mapper.html) · [Mihomo TUN configuration](https://wiki.metacubex.one/en/config/inbound/tun/)

## Summary of Diagnostic Patterns

Use the original operation and execution context to isolate the first failing stage. Gather sanitized observations, apply one approved change, and verify the same stage in the affected client. The [network troubleshooting Skill](../skills/network-troubleshoot/SKILL.md) describes the workflow.

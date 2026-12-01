---
name: network-troubleshoot
description: Diagnose developer network failures such as DNS errors, timeouts, proxy mismatches, TLS failures, HTTP errors, and npm, pip, Git, or Docker connectivity problems. Use when a developer tool, build, container, or application cannot reach its expected service.
metadata:
  version: "0.3.0"
---

# Network Troubleshooting

## 1. Identify the failing request

Use the existing error and operation before asking for more detail. Record the client and version, failing stage, endpoint class, method or protocol, and when it started. Preserve the project, shell or application process, VPN state, and execution environment when comparing results. A test on the host may use a different resolver, proxy, or CA than a test in an IDE extension, WSL, container, Docker daemon, or CI runner.

- Start with read-only checks of the failing service. Use approved endpoints and network paths. Ask before probing an unrelated service and keep private names on the approved resolver.
- Keep credentials, tokens, headers, bodies, full URLs, proxy values, internal hosts, IPs, and raw logs or configs out of tool output and chat. Reduce output locally before the assistant receives it. Prefer presence flags, error classes, statuses, and durations. If local reduction is impractical, give the user a private inspection step and ask for the relevant sanitized observation.
- Separate diagnosis from changes. Get approval for operations that can write files, send a mutating request, restart a service, or change proxy, DNS, registry, tool, or trust settings. Use an approved proxy and CA. Keep certificate verification enabled.

## 2. Locate the failing stage

Run only the checks relevant to the observed error. A symptom identifies where to investigate next and may have several causes.

| Symptom | First distinction |
| --- | --- |
| `ENOTFOUND`, `EAI_AGAIN`, curl `5` or `6` | Which name failed, the target or the proxy? Which process resolved it? |
| `ECONNREFUSED`, `ECONNRESET`, `ETIMEDOUT`, curl `7` or `28` | Did the client reach the expected TCP port? Did it fail during connect, TLS, or a later read? |
| TLS alerts, `UNABLE_TO_VERIFY_LEAF_SIGNATURE`, curl `35` or `60` | Is this a handshake error or a trust, hostname, or validity failure? Which peer presented the certificate? |
| `ERR_PROXY_CONNECTION_FAILED`, HTTP `407`, CONNECT failure | Is the configured proxy reachable, selected for this URL, and accepting the request? |
| HTTP `401`, `403`, `429`, `502`, `503`, `504` | Did the response come from the origin, gateway, or proxy? Is the original operation authorized and safe to retry? |

### DNS and TCP

1. Check the resolver used by the failing process. Node's `dns.lookup` uses operating-system resolution, while `dns.resolve*` sends DNS queries. The app may also use its own DoH client or delegate resolution to a proxy. If using `dig` or `nslookup` for comparison, ask for A and AAAA separately and record the result class rather than dumping answers.
2. Inspect the effective resolver privately. On Linux, use `getent ahosts` for the OS lookup and `resolvectl query` and `resolvectl status` if `systemd-resolved` is in use. On macOS, use `dscacheutil -q host -a name` and `scutil --dns`. On Windows, use `Resolve-DnsName` and inspect the configured DNS servers. Summarize only which resolver path succeeded. Distinguish `NXDOMAIN` (name missing), `NOERROR` without the requested record, `SERVFAIL`, `REFUSED`, and a timeout. VPN split DNS and CDN location can legitimately produce different answers.
3. Test the exact TCP endpoint from the failing environment. Use `nc -z -w 5` on Linux where supported, `nc -z -G 5` on macOS, or `Test-NetConnection -InformationLevel Quiet -WarningAction SilentlyContinue` on Windows with a tool timeout. Suppress detailed output or inspect it privately. If the service is local, check the expected bind address and port. ICMP may be filtered and a silent traceroute hop may still forward traffic. Compare IPv4 and IPv6 separately when the affected runtime and path support both. A proxy changes what a TCP or address-family probe measures.

### HTTP and proxy paths

For a safe, credential-free HTTP(S) URL, use a bounded GET and record only the fields below. A GET probe verifies that HTTP reached the selected endpoint. It may produce a different result from an authenticated request or a different method. Use the original client's sanitized signal for those operations.

```bash
# POSIX shell. Set target_url privately to an authorized, credential-free URL.
# Leave userinfo, access tokens, query strings, and sensitive paths out of the probe.
probe_http() {
  rc=0
  curl -q -s --proto '=http,https' --connect-timeout 5 --max-time 15 \
    -o /dev/null \
    -w 'http=%{http_code} connect_http=%{http_connect} dns_done=%{time_namelookup}s tcp_done=%{time_connect}s tls_done=%{time_appconnect}s total=%{time_total}s\n' \
    "$@" -- "$target_url" 2>/dev/null || rc=$?
  printf 'curl_exit=%s\n' "$rc"
}

probe_http
```

The timing fields are cumulative. In proxied requests, DNS and TCP timings can describe the proxy. An HTTP response can arrive with curl exit `0` even when the status is `4xx` or `5xx`. With HTTPS over HTTP CONNECT, check `connect_http` separately from the origin status. `-q` makes this an isolated curl probe by skipping its user config file. In Windows PowerShell, use `curl.exe` with `-o NUL` and read `$LASTEXITCODE` separately. Use HEAD only when the endpoint is known to support it and the comparison calls for it.

When both network paths are authorized, compare the same URL from the same runtime environment. Use only a known, credential-free proxy endpoint with this example.

```bash
probe_http --noproxy '*'
probe_http --proxy "$proxy_url" --noproxy ''
```

`--noproxy '*'` disables curl's application proxy for that probe. VPN, TUN, and system routing still apply. `--noproxy ''` prevents an inherited `NO_PROXY` from silently skipping the specified proxy. In curl, lowercase `http_proxy` governs HTTP, scheme-specific variables take precedence over `ALL_PROXY`, and `socks5://` and `socks5h://` resolve the target locally and at the proxy respectively.

If an application's UI works while its backend fails, compare the endpoint, resolver, proxy, configuration precedence, CA selection, and process environment for each component. Inspect settings without emitting their values. A fresh terminal cannot establish what a running application or daemon inherited. Confirm the proxy listener from the process's own network context before testing its egress. Do not assume a listening port speaks the expected proxy protocol.

For a POSIX shell failure, this reports which proxy environment variables are present in that shell.

```bash
for name in http_proxy https_proxy all_proxy no_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY NO_PROXY; do
  if printenv "$name" >/dev/null 2>&1; then
    printf '%s is set\n' "$name"
  fi
done
```

- Chromium networking and a native child process may use different proxy settings. Native Node proxy environment support is opt-in on supported versions. Check whether the application actually enables it.
- gRPC-Go supports `HTTPS_PROXY` and `NO_PROXY` for HTTP CONNECT. gRPC C-core also supports proxy variables. Check the implementation, channel settings, and proxy scheme.
- A TUN interface can affect more than the failing process. Coverage depends on routing rules, address family, DNS configuration, and exclusions.

[Node enterprise networking](https://nodejs.org/learn/http/enterprise-network-configuration) · [gRPC-Go proxy support](https://github.com/grpc/grpc-go/blob/master/Documentation/proxy.md) · [gRPC C-core proxy support](https://grpc.github.io/grpc/core/md_doc_core_default_http_proxy_mapper.html) · [Mihomo TUN configuration](https://wiki.metacubex.one/en/config/inbound/tun/)

### TLS

Start with the failing client and normal protocol negotiation. Check whether the error concerns the origin or the HTTPS proxy. Confirm the system clock, certificate validity and hostname, the intermediates presented by the peer, and the trust store the actual client uses. An early reset or absent peer certificate has several possible causes, including an incorrect port, rejected SNI, an incompatible protocol, or a proxy issue.

Inspect the peer chain locally if needed. Use `openssl s_client` with explicit `-servername` for the DNS name and, on versions that support them, `-verify_hostname` and `-verify_return_error` for a strict check against that OpenSSL trust store. `-showcerts` lists the certificates presented by the peer. Platform TLS backends and other clients can have different trust stores, so repeat verification in the failing client. For enterprise TLS inspection, use a verified organizational CA via the supported client-specific option. For example, use `--cacert` in curl for the origin, `--proxy-cacert` for an HTTPS proxy, `NODE_EXTRA_CA_CERTS` with Node, and `PIP_CERT` with pip.

[curl CA configuration](https://curl.se/docs/sslcerts.html) · [OpenSSL s_client](https://docs.openssl.org/3.6/man1/openssl-s_client/) · [pip HTTPS certificate verification](https://pip.pypa.io/en/stable/topics/https-certificates/)

### Package managers, Git, and Docker

| Tool | Check the failing path | Choose a scoped fix after confirming the cause |
| --- | --- | --- |
| npm, pnpm, Yarn | Identify the package, version, and registry scope from the failure. Check whether the project's settings, environment, or user settings select the registry and proxy. Registry probes may write local logs or caches. | Adjust the relevant scope with approval. Preserve the lockfile and use the tool's supported CA setting. Avoid cache cleaning for a connectivity error. |
| pip | Identify the interpreter (`python -m pip`), package source, and any proxy or CA overrides. Keep private index URLs out of logs. | Use approved indexes with TLS verification. Recent pip uses system certificates in addition to certifi on supported Python versions. Use a scoped CA bundle if required. |
| Git | Identify HTTPS or SSH and whether the failure occurred during authentication or transfer. `git ls-remote` against the original authorized remote checks read access and may invoke credential helpers. Suppress raw output and avoid a push as a probe. | Check `http.proxy` or a URL-scoped `http.<url>.proxy` for HTTPS. Check SSH settings for SSH. Use a verified CA with the applicable Git TLS backend. |
| Docker | Identify the selected context, daemon, and builder. Separate image registry access, build networking, and network access inside a running container. | Configure Docker Desktop through its proxy settings. For Docker Engine, use its daemon configuration or service environment, accounting for rootless or remote engines. Client proxy settings apply to containers/build arguments. A pull may cache an image, and a daemon restart can interrupt workloads. |
| Gradle or Maven | Identify the failing repository and the runtime's effective JVM or Maven settings. | Change only the relevant project, process, or repository scope. Preserve approved repository and proxy policy. |

[npm cache behavior](https://docs.npmjs.com/cli/v11/commands/npm-cache/) · [Git configuration](https://git-scm.com/docs/git-config) · [Docker Engine proxy](https://docs.docker.com/engine/daemon/proxy/) · [Docker Desktop proxy](https://docs.docker.com/desktop/settings-and-maintenance/settings/#proxies) · [Docker client proxy](https://docs.docker.com/engine/cli/proxy/)

## 3. Apply one fix and verify

- Report the first demonstrated failing stage, the evidence, and any remaining hypotheses. Prefer a reversible process-level or project-level change. Record the old setting and give a rollback before proposing persistent changes.
- For a suspected DNS or routing issue, fix the demonstrated resolver or path. A public DNS change can break internal name resolution. For a registry failure, confirm that any organization-approved mirror has the package and provenance the project expects.
- Interpret HTTP `403` as a refusal and identify the responding layer before changing network settings. `407` is proxy authentication. `429` indicates rate limiting. For a transient `429` or `5xx`, honor `Retry-After` when present and use bounded backoff for requests known to be safe to retry. Follow the service's idempotency guidance for writes.
- Verify through the original client and execution context. Re-run the original operation only if it is safe and authorized to repeat. Otherwise use a read-only check that tests the repaired stage and say what remains unverified.

[HTTP semantics and idempotency](https://datatracker.ietf.org/doc/html/rfc9110#section-9.2.2) · [HTTP 429](https://datatracker.ietf.org/doc/html/rfc6585#section-4) · [curl exit codes](https://curl.se/libcurl/c/libcurl-errors.html)

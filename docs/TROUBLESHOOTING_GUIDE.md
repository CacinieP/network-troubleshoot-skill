# Network Troubleshooting Reference Guide

## Table of Contents

1. [Diagnostic Commands](#diagnostic-commands)
2. [Error Pattern Catalog](#error-pattern-catalog)
3. [Resolution Playbooks](#resolution-playbooks)
4. [Platform-Specific Guides](#platform-specific-guides)
5. [Tool-Specific Configuration](#tool-specific-configuration)

## Diagnostic Commands

Start with the failing application, destination, and environment. Run the smallest authorized probe from the same network context as the failure. A host shell, an IDE child process, a container, and a remote daemon can each use different DNS, proxy, and trust settings.

Report exit codes, response codes, timings, and whether relevant settings are present. Keep raw config, URLs containing credentials or query tokens, headers, bodies, internal addresses, and unfiltered traces out of agent logs and transcripts. Where commands below show local network or certificate details, filter their output before returning it. Truncation alone leaves secrets intact and a pipeline can hide the probe's exit status. Get approval before changing system settings, trust stores, package sources, lockfiles, or service state.

### Quick Health Check

Set the host and URL to the affected service. Use a credential-free URL for a known safe GET endpoint, such as an approved health endpoint. Use the failing client itself if its authentication or request method is relevant. Bound both connection and total time and record the transport exit code and HTTP status separately.

```bash
target_host='service.example'
target_url='https://service.example/health'

curl -q --silent --output /dev/null --connect-timeout 5 --max-time 15 \
  --write-out 'http=%{http_code} connect=%{time_connect} tls=%{time_appconnect} total=%{time_total}\n' \
  "$target_url"
printf 'curl_exit=%s\n' "$?"
```

Any HTTP response establishes that an HTTP peer answered. Identify whether the origin, proxy, or gateway responded. A HEAD request can be handled differently from GET. Redirects may lead to another host, so inspect the redirect locally before following it. [curl options and exit codes](https://curl.se/docs/manpage.html)

### DNS Debugging

Start with the operating system's resolver and compare A and AAAA results from the failing process's environment. Check split DNS, VPN, per-interface resolvers, and hosts overrides when results differ. Applications that use their own resolver or an HTTP proxy can resolve through a different path.

| Platform | System lookup or settings to inspect locally |
| --- | --- |
| Linux | `getent ahosts "$target_host"` and, on systemd-resolved, `resolvectl query "$target_host"` and `resolvectl status` |
| macOS | `dscacheutil -q host -a name "$target_host"` and `scutil --dns` |
| Windows PowerShell | `Resolve-DnsName -Name $TargetHost` and `Get-DnsClientServerAddress` |

A query with `dig` probes DNS directly. Compare its response code and records with the system lookup, preserving the distinction between NXDOMAIN, SERVFAIL, and a resolver timeout. Use an alternate resolver only when it is approved for the destination. A public resolver cannot verify a private namespace.

```bash
dig +time=2 +tries=1 "$target_host" A
dig +time=2 +tries=1 "$target_host" AAAA
```

[systemd resolvectl](https://www.freedesktop.org/software/systemd/man/latest/resolvectl.html) · [Windows Resolve-DnsName](https://learn.microsoft.com/en-us/powershell/module/dnsclient/resolve-dnsname)

### Port and Connectivity

Use the affected host and port. Treat ping as an optional ICMP signal. A host or firewall can drop ICMP while TCP and HTTPS continue to work.

```bash
# macOS. On Linux netcat implementations that support it, use -w 3 in place of -G 3.
nc -z -G 3 "$target_host" 443 >/dev/null 2>&1
printf 'tcp_probe_exit=%s\n' "$?"
```

```powershell
$TargetHost = 'service.example'
Test-NetConnection -ComputerName $TargetHost -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue
```

For intermittent failures, compare repeated bounded checks from the same environment. On an approved direct route, compare IPv4 and IPv6 separately if dual-stack behavior is suspect. Through a proxy, address family flags may select the proxy's address family. A traceroute with missing intermediate replies is insufficient evidence of packet loss at the destination. [Systemd resolvectl and address families](https://www.freedesktop.org/software/systemd/man/latest/resolvectl.html) · [Windows Test-NetConnection](https://learn.microsoft.com/en-us/powershell/module/nettcpip/test-netconnection)

### SSL/TLS Debugging

Inspect the certificate validity period, hostname, issuer, and chain with the client's effective proxy and CA settings. Check the local clock. Use OpenSSL 3.x to compare an approved direct handshake with the client result. If the local `openssl` executable lacks these options, use the bounded curl probe and the failing client's TLS diagnostics. Include SNI and hostname verification, stop on verification failure, and use a timeout in the tool runner. Inspect detailed output locally because it can contain internal certificate names.

```bash
openssl s_client -connect "${target_host}:443" -servername "$target_host" \
  -verify_hostname "$target_host" -verify_return_error -brief </dev/null
```

A successful OpenSSL check confirms the trust settings and route of that probe. A client on another route or using a different trust store can still fail. An absent peer certificate can also result from proxy, framing, or early connection failures. Keep certificate verification enabled while narrowing down which endpoint or trust store needs attention. [OpenSSL s_client](https://docs.openssl.org/3.6/man1/openssl-s_client/)

## Error Pattern Catalog

| Signal | Check first |
| --- | --- |
| `ENOTFOUND`, `EAI_AGAIN` | Application resolver, actual hostname, hosts override, and configured DNS |
| `ECONNREFUSED`, `ECONNRESET`, `ETIMEDOUT`, `EPIPE` | Actual hop, address family, port, and phase of failure |
| `HPE_INVALID_CONSTANT` | Wrong protocol or malformed response from an origin, proxy, or other intermediary |
| `UNABLE_TO_VERIFY_LEAF_SIGNATURE`, `CERT_HAS_EXPIRED` | Certificate chain, CA trust, validity period, hostname, and clock |
| `ERR_OSSL_EVP_UNSUPPORTED` | Runtime and dependency crypto compatibility |

| HTTP response | Check first |
| --- | --- |
| 401 | Origin authentication and credential validity |
| 403 | Authorization, server policy, or WAF response |
| 407 | Authentication required by the proxy |
| 408 | Whether the server timed out while receiving the request |
| 429 | Rate limit scope and `Retry-After` |
| 502 | Invalid response received by a gateway from its upstream |
| 503 | Temporary service unavailability and `Retry-After`, when provided |
| 504 | Gateway timed out waiting for its upstream |

Retry transient failures with a limit and honor `Retry-After` when supplied. For writes, check whether the original operation may have succeeded and whether its retry would be safe. Diagnose browser CORS failures from the client console and preflight response. [HTTP semantics](https://www.rfc-editor.org/rfc/rfc9110) · [HTTP 429](https://www.rfc-editor.org/rfc/rfc6585#section-4)

| curl exit | Meaning |
| --- | --- |
| 5 / 6 | Could not resolve proxy / target host |
| 7 | Could not connect to host or proxy |
| 22 | HTTP error reported when `--fail` or `--fail-with-body` is enabled |
| 28 | Operation timed out |
| 35 | TLS connection failed |
| 52 / 56 | Empty response / network receive failure |
| 60 | Peer certificate verification failed |
| 77 | Could not read the CA certificate file |

[curl exit code reference](https://curl.se/docs/manpage.html#EXIT-CODES)

## Resolution Playbooks

### Playbook 1: "No Internet"

1. Check the affected link and route from the process or host where the command failed.
2. Resolve the destination through the system resolver. Check interface-specific DNS and VPN settings when private records fail.
3. Check TCP and HTTPS using the legitimate proxy or direct route required for the target. Separate local reachability, DNS, transport, TLS, HTTP, and application authentication.
4. Confirm using the original safe operation or an authorized read-only equivalent. Preserve settings and capture the smallest reproducible failure if the issue persists.

### Playbook 2: "npm install Fails"

1. Identify the failing package manager, package or scope, registry, and phase. Registry metadata, tarball downloads, dependency resolution, and lifecycle scripts can fail separately.
2. Run `npm ping` against the applicable registry. It exercises the ping endpoint and authentication. Confirm the same package and version via `npm view "$package_spec" version`, keeping package names and registry details local when sensitive.
3. Treat authorization, missing versions, timeouts, and certificate failures separately. If a lifecycle step is failing, identify the actual binary or download endpoint. Keep the lockfile intact. Use `npm cache verify` only for a suspected cache issue and account for its garbage collection.
4. Retry an installation with approval in the target environment. In CI, use the project's existing frozen install workflow, such as `npm ci` where applicable.

[npm ping](https://docs.npmjs.com/cli/v11/commands/npm-ping/) · [npm cache](https://docs.npmjs.com/cli/v11/commands/npm-cache/) · [npm ci](https://docs.npmjs.com/cli/v11/commands/npm-ci/)

### Playbook 3: "Git Push/Pull Fails"

1. Identify the failing remote and transport locally. Check the actual push destination if it differs from the fetch destination.
2. Run `git ls-remote origin` against the affected remote, substituting its name if needed. Keep its output local or suppress it and report the exit status. This checks remote discovery and authentication for a read operation.
3. For HTTPS, check applicable `http.proxy`, URL-specific or remote-specific configuration, credential helper, and CA trust. For SSH, check the effective host and port and the identity and host key selected by SSH.
4. If reads succeed but pushes fail, check the authorization for writes and server-side rules before retrying the push.

[Git configuration](https://git-scm.com/docs/git-config) · [Git ls-remote](https://git-scm.com/docs/git-ls-remote)

### Playbook 4: "Docker Pull Fails"

1. Run `docker context show` and `docker version` locally. Check which daemon the client is talking to, accounting for context and environment overrides, and whether it answers.
2. Identify the exact registry, repository, tag or digest, and platform. Distinguish registry authentication, TLS, rate limits, missing images, and unsupported platforms. A pull from Docker Hub does not exercise a private registry.
3. Check proxy and CA settings at the daemon or builder that performs the failing request. See [Docker configuration](#docker) for Docker Desktop, Engine, and remote context differences.
4. Retest the original image and platform after approval. A pull writes to the image store.

[Docker contexts](https://docs.docker.com/engine/manage-resources/contexts/) · [Docker image pull](https://docs.docker.com/reference/cli/docker/image/pull/) · [Docker Hub pull limits](https://docs.docker.com/docker-hub/usage/pulls/)

### Playbook 5: "SSL/TLS Certificate Error"

1. Confirm which TLS session failed. HTTPS proxy connections can have their own TLS trust requirements before the origin session begins.
2. Check the local clock, certificate dates, hostname, and client trust store. If the origin omits an intermediate or serves an expired certificate, have the endpoint owner fix the chain.
3. For an approved private CA, obtain its bundle through a trusted channel and apply it to the affected client, daemon, or operating system with approval. Verify the same request using normal validation.

### Playbook 6: "Proxy Layer Mismatch — App Works Partially"

1. Identify the failing process and destination. Working login and failing API calls can use different endpoints, network stacks, credentials, or proxy settings.
2. Check which layer each component uses. Compare application or browser settings, system proxy or PAC, job or process environment, client-specific settings, and any VPN routes. Check whether the configured proxy listens and whether the destination matches a proxy exclusion.
3. Where both paths are approved, compare the same URL with the same curl options subject to the proxy settings below. Here `-q` is first to skip curl's default config file. The proxied probe clears curl's exclusion list for this invocation, so run it only for a destination that is approved to traverse the named proxy. A direct probe bypasses the application proxy and still follows the operating system's routes.
4. Use the narrowest approved client or process configuration. Restart only the affected process if it reads settings at startup. Verify the previously failing operation.

```bash
approved_proxy='http://proxy.example:3128'

curl -q --noproxy '*' --silent --output /dev/null \
  --connect-timeout 5 --max-time 15 --write-out 'http=%{http_code}\n' "$target_url"
printf 'direct_curl_exit=%s\n' "$?"

curl -q --proxy "$approved_proxy" --noproxy '' --silent --output /dev/null \
  --connect-timeout 5 --max-time 15 --write-out 'http=%{http_code} proxy_connect=%{http_connect}\n' "$target_url"
printf 'proxied_curl_exit=%s\n' "$?"
```

| Client | What to check |
| --- | --- |
| curl | Proxy and exclusion variables, the lowercase `http_proxy` convention, and command or config overrides |
| Go default HTTP transport | `HTTP_PROXY`, `HTTPS_PROXY`, and `NO_PROXY`, or lowercase forms |
| grpc-go default dialer | `HTTPS_PROXY` and `NO_PROXY` for HTTP CONNECT. A custom dialer can behave differently |
| Python `urllib.request` | Scheme-specific proxy variables first, then macOS or Windows system proxy when no proxy variables are configured |
| Node.js core HTTP | Supported Node versions can use built-in environment proxying when enabled with `NODE_USE_ENV_PROXY=1` or `--use-env-proxy`. Client libraries and custom agents may have their own settings |
| Electron and IDEs | Check the network client that makes the request. An extension host or native helper can use separate settings from the UI |
| VPN or TUN | Check the effective route, including split routes and exclusions |

[curl proxy environment](https://curl.se/libcurl/c/libcurl-env.html) · [Go net/http](https://pkg.go.dev/net/http#ProxyFromEnvironment) · [grpc-go proxy behavior](https://github.com/grpc/grpc-go/blob/master/Documentation/proxy.md) · [Python urllib](https://docs.python.org/3/library/urllib.request.html#urllib.request.getproxies) · [Node.js proxy support](https://nodejs.org/api/http.html#built-in-proxy-support)

## Platform-Specific Guides

### Windows

Use native PowerShell for DNS and TCP. Explicitly call `curl.exe` where `curl` may be an alias. Check the failing process's environment, its application proxy, Windows Internet Settings, and WinHTTP separately when relevant.

```powershell
$TargetUrl = 'https://service.example/health'
curl.exe -q --silent --output NUL --connect-timeout 5 --max-time 15 --write-out 'http=%{http_code}\n' $TargetUrl
"curl_exit=$LASTEXITCODE"

'HTTP_PROXY', 'HTTPS_PROXY', 'ALL_PROXY', 'NO_PROXY' | ForEach-Object {
    "$_ configured for this process: $([bool][Environment]::GetEnvironmentVariable($_, 'Process'))"
}
```

### Linux

Use `ip route show default` and `ip -6 route show default` for default routes and `ss -ltn` for local listeners. On systems using systemd-resolved, use `resolvectl status` for per-link DNS. Run the check from the affected container or service context when it differs from the shell. Review route, resolver, and listener details locally.

### macOS

Use `route -n get default` for the default route and `lsof -nP -iTCP -sTCP:LISTEN` for listeners. Inspect `scutil --dns` for scoped DNS and `scutil --proxy` for current system proxy settings locally. Check the actual network service and process with the failure.

For a POSIX shell on Linux or macOS, check both proxy-variable casings without printing values.

```bash
for key in http_proxy https_proxy all_proxy no_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY NO_PROXY; do
  if printenv "$key" 2>/dev/null | grep -q .; then
    printf '%s configured\n' "$key"
  fi
done
```

## Tool-Specific Configuration

### npm

Use registry configuration for the affected package scope and preserve the repository's configured source for private packages. For an approved public mirror comparison, use a one-command registry option with an unscoped public package. Use a trusted CA file with `--cafile` for a scoped npm probe when required, or the project's approved npm configuration. Keep credential settings scoped to their registry. In pnpm, check its version and effective npm-compatible registry, authentication, TLS, and proxy settings as well as the workspace configuration.

```bash
npm view "$public_package_spec" version --registry=https://registry.npmmirror.com
npm ping --cafile=/path/to/approved-ca-bundle.pem
```

[npm configuration](https://docs.npmjs.com/cli/v11/using-npm/config/) · [npm credential scoping](https://docs.npmjs.com/cli/v11/configuring-npm/npmrc/#auth-related-configuration) · [pnpm settings](https://pnpm.io/settings) · [npmmirror](https://npmmirror.com/)

### pip

Use the interpreter for the affected environment and inspect package index metadata before reinstalling. For example, use `python -m pip index versions "$package_name"` against the effective index. An approved public mirror can be tested with an invocation-scoped `--index-url` and a public package in an environment without extra indexes or `find-links` overrides. Keep private package lookups on approved private indexes. Avoid mixing public and private packages via pip's `--extra-index-url` because pip selects candidates across indexes.

pip 24.2 and newer use system certificates in addition to certifi on Python 3.10 and newer. For a trusted custom bundle, use `--cert` or `PIP_CERT` for the affected invocation. uv defaults to bundled Mozilla roots and supports using system trust via `--system-certs` in current releases. For uv index resolution, preserve the default `first-index` strategy and use an explicit project index when a dependency is tied to a specific source.

```bash
python -m pip index versions "$public_package_name" --index-url https://pypi.tuna.tsinghua.edu.cn/simple
python -m pip index versions "$package_name" --cert /path/to/approved-ca-bundle.pem
```

[pip HTTPS certificates](https://pip.pypa.io/en/stable/topics/https-certificates/) · [pip index sources](https://pip.pypa.io/en/stable/cli/pip_install/#examples) · [uv TLS certificates](https://docs.astral.sh/uv/concepts/authentication/certificates/) · [uv package indexes](https://docs.astral.sh/uv/concepts/indexes/) · [Tsinghua PyPI mirror](https://mirrors.tuna.tsinghua.edu.cn/help/pypi/)

### Git

Git uses `http.proxy` for both HTTP and HTTPS and supports `remote.<name>.proxy` for individual remotes. Use an approved proxy or CA bundle for a single HTTPS read probe before changing persistent config. Prefer the configured credential helper for secrets and review any detailed trace locally before sharing it.

```bash
git -c remote.origin.proxy=http://proxy.example:3128 ls-remote origin >/dev/null 2>&1
printf 'git_proxy_probe_exit=%s\n' "$?"

git -c http.sslCAInfo=/path/to/approved-ca-bundle.pem ls-remote origin >/dev/null 2>&1
printf 'git_ca_probe_exit=%s\n' "$?"
```

On Git for Windows using Schannel, check the Windows certificate store and backend settings. For SSH remotes, apply the organization's SSH configuration and host key requirements. HTTP CA and proxy settings apply to the HTTPS transport. [Git HTTP configuration](https://git-scm.com/docs/git-config#Documentation/git-config.txt-httpproxy) · [Git TLS configuration](https://git-scm.com/docs/git-config#Documentation/git-config.txt-httpsslCAInfo)

### Docker

- **Docker Desktop** configures proxies through Settings → Proxies. Check the Containers proxy for image pulls and the Docker Desktop proxy for app-level requests and as a fallback for pulls. Docker Desktop ignores the `proxies` section of `daemon.json`.
- **Docker Engine** uses daemon settings or the daemon's startup environment. Use the supported daemon configuration for the engine version and operating system. With rootless Linux Engine, the default config file is under `~/.config/docker/` unless `XDG_CONFIG_HOME` is set.
- **Remote context** applies settings on the host running the daemon. Check that the selected proxy is reachable from that host. A loopback address points back to the daemon's host or namespace.
- **Build and container requests** can use separate client or builder settings. Determine whether failure occurs fetching a base image, in a build step, or inside a running container.

Example `daemon.json` proxy fragment for Docker Engine 23+. With approval, merge it into the daemon configuration and use `dockerd --validate --config-file /path/to/daemon.json` on that host. Arrange any restart with the service owner and retain the previous configuration for rollback.

```json
{
  "proxies": {
    "http-proxy": "http://proxy.example:3128",
    "https-proxy": "http://proxy.example:3128",
    "no-proxy": "localhost,127.0.0.1"
  }
}
```

For registry trust failures, configure the registry's verified CA for the daemon. Docker Engine's `registry-mirrors` applies to Docker Hub. For a managed mirror, confirm its supported registries, network and account requirements, access controls, and image availability.

[Engine proxy settings](https://docs.docker.com/engine/daemon/proxy/) · [Desktop proxy settings](https://docs.docker.com/desktop/settings-and-maintenance/settings/#proxies) · [Daemon configuration paths and validation](https://docs.docker.com/reference/cli/dockerd/) · [Build and container proxies](https://docs.docker.com/engine/cli/proxy/) · [Registry CA certificates](https://docs.docker.com/engine/security/certificates/) · [Docker Hub mirrors](https://docs.docker.com/docker-hub/image-library/mirror/)

### Gradle

Check the failing repository or distribution host and the JDK used by Gradle. An approved proxy can be set for the matching HTTP or HTTPS scheme in local Gradle properties. Keep credentials out of project files and logs. [Gradle networking](https://docs.gradle.org/current/userguide/networking.html)

### Maven

Check Maven's effective repository and mirror selection and the JDK's trust store. Configure approved proxies in the appropriate Maven `settings.xml` and scope a mirror to the intended repository IDs. Keep private repository and credential settings local. [Maven proxy settings](https://maven.apache.org/guides/mini/guide-proxies.html) · [Maven mirror settings](https://maven.apache.org/guides/mini/guide-mirror-settings.html)

# Security Hardening Checklist

This project is powerful by design: it bridges WhatsApp messages to automation on your machine.
Treat it like remote admin access.

## Must-Do Defaults

- Use a **dedicated WhatsApp number**.
- Keep `REPLY_MODE=codex` on **read-only** until you are comfortable:
  - `CODEX_SANDBOX=read-only` (default)
- Do not respond to unknown senders:
  - Use owner pairing (`PAIR <code>`) or set `OWNER_NUMBERS` / `OWNER_JIDS`.

## HTTP Exposure

- Prefer `HOST=127.0.0.1`.
- If you must expose HTTP:
  - Set `GATEWAY_ADMIN_TOKEN`.
  - Put it behind a reverse proxy with TLS.
  - Firewall the port to your IPs only.

## Operational Safety

- Avoid logging message bodies.
- Keep auth state (`AUTH_STATE_DIR`) on a durable disk and back it up.
- Add rate limiting and monitor for unusual inbound volume.

## If You Enable Writes

If you set `CODEX_SANDBOX=workspace-write` (or worse):

- Restrict `CODEX_WORKDIR` to a single repo directory.
- Consider a second factor (PIN/allowlist).
- Keep the machine user account locked down.

## Pairing and recovery

- A pairing code is accepted only from a personal chat. Groups require
  an explicit group entry in `OWNER_JIDS` together with `ALLOW_GROUPS=true`.
- When no owner is configured in the environment, a missing `owner.json`
  permits first pairing only in a private interactive CLI. On a headless host,
  preconfigure the owner or complete first setup privately and reuse the
  resulting auth directory. An unreadable or damaged file stops startup. Restore
  it from a trusted backup and check directory permissions before retrying.
- The auth directory must support hard links. A complete owner record is
  published before the account is authorized, without replacing an owner
  record created by another process.
- Avoid sharing terminal output containing a QR or pairing code. QR data
  is discarded when the connection opens or closes.
- `scripts/init_gateway.sh` copies the template sources and examples only.
  Keep credentials and session state outside those source directories.
  When adding a source file, update the generator list and the Docker build
  allowlist in `assets/gateway-template/.dockerignore` together.
- Prefer `GATEWAY_ADMIN_TOKEN` over the legacy `--token` option. Use HTTPS
  for remote helpers. Avoid collecting terminal output or process environments
  in diagnostics.

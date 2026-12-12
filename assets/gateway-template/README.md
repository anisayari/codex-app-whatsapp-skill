# WhatsApp Web Gateway (Baileys)

Non-official WhatsApp Web gateway with:

- ✅ `/init` onboarding (explicit risk consent + QR)
- 🔐 owner pairing (send: `PAIR <code>` from your phone)
- 📟 `/status` command + `GET /status`
- 🔁 `/update` (git pull) if this folder is a git repo
- 🤖 `REPLY_MODE=codex` to talk to your local Codex CLI
- 🌐 HTTP endpoints for basic ops (`/health`, `/status`, `/qr`, `/init`, `/send`)

## Risk

This is a **non-official** integration (WhatsApp Web). It can break or lead to account restrictions/bans.
Use a dedicated number.

## Quick Start (Node)

```bash
cp .env.example .env
npm ci
npm run dev
```

Run the first setup in a private interactive terminal with `ENABLE_CLI=true`. Keep both input and output attached to the terminal. Do not pipe the session to a file, screen recorder or log collector.

1. Run `/init` and read the notice. Type `yes` to consent.
2. Scan the QR when prompted. Wait for the connection to open.
3. If an owner is needed, send the displayed `PAIR <code>` from your phone in a direct chat.
4. Check `/status` for the paired state, then use `/exit` before restarting elsewhere.

## Running without an interactive terminal

Use the same private auth directory after first setup. The mounted directory must preserve both the owner record and the session. Alternatively, configure `OWNER_NUMBERS` or `OWNER_JIDS` before starting. Keep these settings private.

Without an owner, a headless gateway reports the setup requirement and rejects `POST /init` with HTTP 409 before opening any WhatsApp connection. The CLI stays disabled when input or output is redirected. A configured owner can still use the existing admin API. The service never prints QR or pairing data to its automated logs. Treat admin API responses as private.

### Docker

The included Compose service mounts `./auth_state`. For unattended operation, provision the owner as described above, set `ENABLE_CLI=false` and configure `GATEWAY_ADMIN_TOKEN`. Review the host port mapping before exposing HTTP. The default `HOST=127.0.0.1` listens only inside the container.

```bash
docker compose up --build
```

Starting the container does not start a messaging session. Each startup still requires explicit `/init` consent through the admin interface.

## HTTP API

If `GATEWAY_ADMIN_TOKEN` is set, call admin endpoints with:

```
Authorization: Bearer <token>
```

Endpoints:

- `GET /health` (no auth)
- `GET /status`
- `GET /qr`
- `POST /init` body: `{ "acceptRisk": true }`
- `POST /send` body: `{ "jid": "<jid>", "text": "<message>" }`

## Notes

- You must run `/init` (or `POST /init`) before the gateway starts a WhatsApp session.
- If the session gets logged out, you will need to re-run `/init` and scan a new QR.
- For security, the gateway ignores all WhatsApp messages until it is paired (or `OWNER_*` env vars are set).
- If you bind `HOST` to a non-local address, you must set `GATEWAY_ADMIN_TOKEN`.

## Offline owner and terminal tests

After installing dependencies, run `npm run build && npm test`. The tests
use temporary directories and do not open a WhatsApp connection. Pairing is
restricted to direct messages. Use a local auth directory with hard-link
support and restore a damaged owner file from backup before restarting.

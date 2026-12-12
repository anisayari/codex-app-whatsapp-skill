# WhatsApp Bridge Codex Skill

A Codex skill for building a **non-official WhatsApp Web gateway** (Baileys) that bridges WhatsApp chats with an AI or internal systems, on a **separate server**, without using the WhatsApp Business Platform (Meta/Twilio).

This mirrors an “OpenClaw-style” gateway: a lightweight WhatsApp relay that you can control and host yourself.

**Status:** currently in development. Use at your own risk.

## What This Skill Covers

- Baileys gateway setup with QR auth and reconnection
- Inbound/outbound message flow (two-way chat)
- Dedupe, rate limiting, and loop prevention
- Conversation state + rolling summaries for LLMs
- Ops runbook (health checks, restarts, QR recovery)
- Optional web UI mirror (separate from Codex UI)
- OpenClaw-style onboarding with `/init` and explicit consent

## Important Risk Note

This approach uses **WhatsApp Web** (non-official). It is more fragile and can be subject to account limits/bans if WhatsApp changes policies or detects automation. Use a **dedicated number** and accept the risk.

Security checklist: see `references/security.md`.

## Install in Codex

This repository is a single skill folder. To install it in the Codex app, clone it into your Codex skills directory:

```bash
git clone https://github.com/anisayari/codex-app-whatsapp-skill ~/.codex/skills/whatsapp-bridge
```

If you are using a custom Codex home, replace `~/.codex` with your `CODEX_HOME` path.

### Update

```bash
cd ~/.codex/skills/whatsapp-bridge
git pull
```

Or (recommended), run the updater script:

```bash
~/.codex/skills/whatsapp-bridge/scripts/update_skill.sh
```

### Uninstall

```bash
rm -rf ~/.codex/skills/whatsapp-bridge
```

## Create A Gateway Server (Template)

The skill includes a ready-to-run gateway template.

```bash
~/.codex/skills/whatsapp-bridge/scripts/init_gateway.sh --path ~/whatsapp-gateway
cd ~/whatsapp-gateway
cp .env.example .env
npm ci
npm run dev
```

For “talk to my Codex”, keep `REPLY_MODE=codex` in `.env` and make sure the Codex CLI is logged in (`codex login`).

For first setup, use a private terminal with interactive input and output. Avoid redirecting the session to a log file. In the gateway CLI, follow these steps.

1. ▶️ Run `/init`
2. ⚠️ Accept risk (yes/no)
3. ✅ Scan the QR
4. 🔐 Pair your phone (one-time): send `PAIR <code>` to the gateway number
5. 📟 Run `/status` (or send `/status` on WhatsApp)

### Running without a terminal

Complete the initial pairing interactively and preserve the private auth directory. Alternatively, configure `OWNER_NUMBERS` or `OWNER_JIDS` before starting. A headless gateway without a configured owner rejects `/init` with HTTP 409. It will never print pairing or QR values into automated logs.

## Remote Ops (Optional)

Use a private terminal and an HTTPS URL for a remote gateway. The helpers use curl 7.55 or newer. Displaying the terminal QR also requires Python 3 or Node.js. In Bash, read the token without putting it into shell history or passing it in the curl command line.

```bash
(
  read -rs -p "Gateway admin token: " GATEWAY_ADMIN_TOKEN
  printf '\n'
  export GATEWAY_ADMIN_TOKEN
  ~/.codex/skills/whatsapp-bridge/scripts/gateway_init.sh --url https://gateway.example.org
  ~/.codex/skills/whatsapp-bridge/scripts/gateway_status.sh --url https://gateway.example.org
)
```

The existing `--token` option still works, but the helper process arguments may be visible to other users. A QR is shown only when standard output is a terminal. A saved session may connect without a QR. Keep status output out of shared logs. Declining the prompt or closing standard input leaves the gateway untouched.

Run `bash scripts/test_helpers.sh` with Python 3 from the repository root for offline generation, recovery and client tests. The HTTP client is simulated and no credentials are needed.

## Smooth Onboarding Flow (Suggested)

The skill expects an **OpenClaw-style** `/init` experience so the user explicitly accepts risk before any WhatsApp session starts.

1. ▶️ Run `/init`
2. ⚠️ Show a clear risk notice and ask for consent (yes/no)
3. ✅ On acceptance, start Baileys and display the QR
4. ❌ On decline, exit cleanly without starting WhatsApp

Example risk notice copy:

"⚠️ This gateway uses WhatsApp Web (non-official). It can be unstable and may lead to account restrictions. Use a dedicated number. Do you accept this risk? (yes/no)"

## CLI Commands (Suggested)

- `/init` → start onboarding and show QR
- `/update` → update via git (skill locally, gateway on the server)
- `/status` → show connection status and current number

## Skill Files

- `SKILL.md` — main instructions and workflow
- `references/baileys-gateway.md` — Baileys setup + message event patterns
- `references/openai-bridge.md` — LLM bridge + conversation state guidance
- `references/ops-runbook.md` — deployment, restarts, health checks
- `references/web-ui-bridge.md` — optional web UI mirror
- `references/init-onboarding.md` — `/init` flow + QR display guidance
- `references/cli-commands.md` — `/update` and `/status` command UX
- `references/quickstart.md` — simplest end-to-end setup
- `references/security.md` — security hardening checklist
- `scripts/init_gateway.sh` — generate the gateway template project
- `scripts/update_skill.sh` — update the skill installation via git
- `scripts/gateway_init.sh` — call gateway `/init` then display the QR from `/qr`
- `scripts/gateway_status.sh` — call gateway `/status`
- `assets/gateway-template/` — the gateway project template (Node/TS)

## Usage Examples (Triggers)

- “Build a WhatsApp gateway without Meta/Twilio”
- “Connect WhatsApp to my AI with Baileys”
- “OpenClaw-style WhatsApp relay”
- “Mirror WhatsApp messages to a web UI”

## What It Does *Not* Do

- It does not directly wire the Codex UI to WhatsApp.
- It does not provide official WhatsApp Business compliance.
- It does not include a full production gateway implementation—this skill guides you to build one.

## Support

If you want me to implement the actual gateway server and deploy it, tell me:

- TypeScript or JavaScript
- Hosting target (VM, Docker, etc.)
- Storage choice (memory, SQLite, Postgres)

## Development

Run the repo checks locally:

```bash
bash scripts/test_skill.sh
```

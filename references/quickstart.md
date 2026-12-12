# Quick Start (User-Friendly)

Use this reference when the user wants the simplest path to a working gateway.

## 1) Update The Skill (optional but recommended)

If the skill was installed via git clone:

- Run `scripts/update_skill.sh` (best effort).
- If the working tree is dirty, warn the user and ask whether to proceed with `--force`.

## 2) Generate A Gateway Project

Use the bundled template:

- Run `scripts/init_gateway.sh --path <output-dir>`
- The output directory becomes the gateway project.

## 3) Deploy To A Separate Server

Recommended options:

- Copy the generated gateway folder to the server (rsync/scp)
- Or commit it to a dedicated gateway repo and deploy from git

If your goal is “talk to my Codex on my computer”, run the gateway on the **same machine** as Codex.

## 4) Run And Onboard

On the server:

- `cp .env.example .env`
- Set `GATEWAY_ADMIN_TOKEN` (recommended)
- Set `REPLY_MODE=codex` (recommended for “talk to my Codex”)
- Ensure the Codex CLI is installed and logged in (`codex login`)
- `npm ci`
- `npm run dev`
- In the CLI, run `/init` → accept risk → scan QR
- Pair your phone (one-time): send `PAIR <code>` to the gateway number
- Run `/status` (or send `/status` on WhatsApp)

For a headless process, complete first setup in a private terminal and reuse the private auth directory. Alternatively, configure `OWNER_NUMBERS` or `OWNER_JIDS` in advance. Without an owner the headless service rejects initialization before connecting.

## 5) Verify /status From Outside (optional)

If HTTP is exposed:

- `GET /health`
- `GET /status` with `Authorization: Bearer <token>`
- Or set `GATEWAY_ADMIN_TOKEN` in a private shell and use the helpers over HTTPS.

```bash
scripts/gateway_init.sh --url https://gateway.example.org
scripts/gateway_status.sh --url https://gateway.example.org
```

## 6) Common Failure Modes

- Logged out: rerun `/init` and rescan QR.
- No QR shown: check logs, or call `GET /qr`.
- Webhook mode failing: verify `WEBHOOK_URL` and return `{ reply: string }`.

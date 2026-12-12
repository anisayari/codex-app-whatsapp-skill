import { jidNormalizedUser } from "@whiskeysockets/baileys";
import { randomInt, randomUUID } from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";

function normalizeJid(jid: string): string {
  return jidNormalizedUser(jid);
}

function isPersonalJid(jid: string): boolean {
  return /^[0-9]+@(s\.whatsapp\.net|lid)$/.test(jid);
}

function numberToJid(input: string): string | null {
  if (!/^\+?[0-9 ().-]+$/.test(input)) return null;
  const digits = input.replace(/\D/g, "");
  if (!digits) return null;
  return normalizeJid(`${digits}@s.whatsapp.net`);
}

function parsePairCommand(text: string): string | null {
  const trimmed = text.trim();
  const match = /^\/?pair\s+([0-9]{6,12})$/i.exec(trimmed);
  return match?.[1] ?? null;
}

function generatePairCode(): string {
  const value = randomInt(10000000, 99999999);
  return String(value);
}

interface OwnerStateFile {
  ownerJids: string[];
}

export class OwnerStore {
  private readonly ownerJids = new Set<string>();
  private pairingCode: string;
  private pairing = false;
  private readonly stateFilePath: string;

  constructor(params: { authStateDir: string; ownerNumbersFromEnv: string[]; ownerJidsFromEnv: string[] }) {
    this.pairingCode = generatePairCode();
    this.stateFilePath = path.join(params.authStateDir, "owner.json");

    for (const n of params.ownerNumbersFromEnv) {
      const jid = numberToJid(n);
      if (!jid) throw new Error("Invalid OWNER_NUMBERS entry");
      this.ownerJids.add(jid);
    }

    for (const j of params.ownerJidsFromEnv) {
      const normalized = normalizeJid(j);
      if (!isPersonalJid(normalized) && !/^[0-9-]+@g\.us$/.test(normalized)) {
        throw new Error("Invalid OWNER_JIDS entry");
      }
      this.ownerJids.add(normalized);
    }
  }

  async loadFromDisk(): Promise<void> {
    if (this.ownerJids.size > 0) return;

    let raw: string;
    try {
      raw = await fs.readFile(this.stateFilePath, "utf8");
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code === "ENOENT") return;
      throw new Error("Cannot read owner.json. Check the auth directory permissions.");
    }

    // Only a missing file permits a new pairing. A malformed file should
    // never silently reopen onboarding to a different account.
    let parsed: OwnerStateFile;
    try {
      parsed = JSON.parse(raw) as OwnerStateFile;
    } catch {
      throw new Error("Invalid owner.json. Restore the owner file from backup.");
    }
    if (!Array.isArray(parsed?.ownerJids) || !parsed.ownerJids.length ||
        !parsed.ownerJids.every(jid => typeof jid === "string" && isPersonalJid(jid))) {
      throw new Error("Invalid owner.json. Expected a list of personal owner JIDs.");
    }
    for (const jid of parsed.ownerJids) this.ownerJids.add(jid);
  }

  isPaired(): boolean {
    return this.ownerJids.size > 0;
  }

  getOwnerJids(): string[] {
    return Array.from(this.ownerJids);
  }

  getPairingCode(): string {
    return this.pairingCode;
  }

  isAllowed(params: { jid: string; allowGroups: boolean }): boolean {
    if (params.jid.endsWith("@g.us")) {
      return params.allowGroups && this.ownerJids.has(params.jid);
    }

    return this.ownerJids.has(params.jid);
  }

  async tryPair(params: { jid: string; text: string }): Promise<boolean> {
    if (this.pairing || this.isPaired() || !isPersonalJid(params.jid)) return false;
    if (parsePairCommand(params.text) !== this.pairingCode) return false;

    this.pairing = true;
    try {
      await this.save(params.jid);
      this.ownerJids.add(params.jid);
      this.pairingCode = generatePairCode();
      return true;
    } finally {
      this.pairing = false;
    }
  }

  private async save(jid: string): Promise<void> {
    const dir = path.dirname(this.stateFilePath);
    await fs.mkdir(dir, { recursive: true, mode: 0o700 });
    const temporary = path.join(dir, `.owner-${randomUUID()}.tmp`);
    const payload: OwnerStateFile = { ownerJids: [jid] };
    try {
      await fs.writeFile(temporary, JSON.stringify(payload, null, 2) + "\n", {
        flag: "wx", mode: 0o600,
      });
      // Publish a complete file exclusively, even across competing processes.
      await fs.link(temporary, this.stateFilePath);
    } finally {
      await fs.rm(temporary, { force: true });
    }
  }
}

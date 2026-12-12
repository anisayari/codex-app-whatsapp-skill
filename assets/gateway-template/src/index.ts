import { loadConfig } from "./config";
import { createReplier } from "./replier";
import { startCli } from "./cli";
import { startHttpServer } from "./http-server";
import { OnboardingDisplay, OWNER_SETUP_REQUIRED } from "./onboarding";
import { OwnerStore } from "./owner-store";
import { StatusStore } from "./status-store";
import { WhatsAppGateway } from "./whatsapp-gateway";

async function main(): Promise<void> {
  const config = loadConfig();
  const startedAt = new Date();

  const status = new StatusStore();
  const owners = new OwnerStore({
    authStateDir: config.authStateDir,
    ownerNumbersFromEnv: config.ownerNumbersFromEnv,
    ownerJidsFromEnv: config.ownerJidsFromEnv,
  });
  await owners.loadFromDisk();
  status.setOwners(owners.getOwnerJids());

  const replier = createReplier(config);
  const display = new OnboardingDisplay(config.enableCli, process.stdin, process.stdout);
  const gateway = new WhatsAppGateway(config, status, owners, replier, display);

  startHttpServer({ config, status, gateway, startedAt });

  if (display.interactive) {
    startCli({ rootDir: process.cwd(), gateway, status });
  } else if (!owners.isPaired()) {
    status.setError(OWNER_SETUP_REQUIRED);
    console.warn(OWNER_SETUP_REQUIRED);
  } else {
    // eslint-disable-next-line no-console
    console.log("No interactive CLI. Use HTTP /init to start.");
  }
}

void main();

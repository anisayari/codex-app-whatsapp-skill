export const OWNER_SETUP_REQUIRED =
  "No owner configured. Pair once with /init in a private interactive terminal, " +
  "or configure OWNER_NUMBERS or OWNER_JIDS before starting without a terminal.";

export class OwnerSetupRequired extends Error {
  constructor() {
    super(OWNER_SETUP_REQUIRED);
  }
}

interface TerminalOutput {
  isTTY?: boolean;
  write(text: string): unknown;
}

/** Private setup values must never go to a service logger or redirected output. */
export class OnboardingDisplay {
  private readonly output: TerminalOutput | null;

  constructor(enableCli: boolean, input: { isTTY?: boolean }, output: TerminalOutput) {
    this.output = enableCli && input.isTTY && output.isTTY ? output : null;
  }

  get interactive(): boolean {
    return this.output !== null;
  }

  requireOwnerIfHeadless(paired: boolean): void {
    if (!paired && !this.interactive) throw new OwnerSetupRequired();
  }

  showQr(ascii: string): void {
    this.output?.write(`${ascii}\n`);
  }

  showPairingCode(getCode: () => string): void {
    if (this.output) {
      this.output.write(`Pair your phone privately. Send PAIR ${getCode()} to the gateway number.\n`);
    }
  }
}

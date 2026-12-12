const { test } = require("node:test");
const assert = require("node:assert/strict");
const { OnboardingDisplay, OwnerSetupRequired } = require("../dist/onboarding.js");
const { StatusStore } = require("../dist/status-store.js");

function setup(enabled, stdin, stdout) {
  const output = [];
  const display = new OnboardingDisplay(enabled, { isTTY: stdin }, {
    isTTY: stdout,
    write: line => output.push(line),
  });
  return { display, output };
}

test("redirected input, captured output and disabled CLI keep setup data private", () => {
  for (const flags of [[true, true, false], [true, false, true], [false, true, true], [true]]) {
    const { display, output } = setup(...flags);
    assert.equal(display.interactive, false);
    display.showQr("synthetic rendering");
    display.showPairingCode(() => assert.fail("Should not request a private value"));
    assert.deepEqual(output, []);
    assert.throws(() => display.requireOwnerIfHeadless(false),
      err => err instanceof OwnerSetupRequired && /OWNER_NUMBERS/.test(err.message));
    assert.doesNotThrow(() => display.requireOwnerIfHeadless(true));
  }
});

test("a private CLI supports first setup without a configured owner", () => {
  const { display, output } = setup(true, true, true);
  assert.equal(display.interactive, true);
  display.requireOwnerIfHeadless(false);
  display.showQr("first line\nsecond line");
  display.showPairingCode(() => "synthetic");
  assert.equal(output.length, 2);
  assert.equal(output[0], "first line\nsecond line\n");
  assert.match(output[1], /PAIR synthetic/);
});

test("a subsequent successful connection clears an earlier setup warning", () => {
  const status = new StatusStore();
  status.setError("Setup required");
  assert.equal(status.toPublicStatus().last_error, "Setup required");
  status.markConnected();
  assert.equal(status.toPublicStatus().last_error, undefined);
});

const { test } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs/promises");
const os = require("node:os");
const path = require("node:path");
const { OwnerStore } = require("../dist/owner-store.js");

async function setup(t) {
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), "gateway-test-"));
  t.after(() => fs.rm(dir, { recursive: true, force: true }));
  const options = { authStateDir: dir, ownerNumbersFromEnv: [], ownerJidsFromEnv: [] };
  return { dir, options, store: new OwnerStore(options) };
}

test("only a direct chat with the current code can pair, once", async t => {
  const { dir, store, options } = await setup(t);
  await store.loadFromDisk();
  const text = "PAIR " + store.getPairingCode();
  for (const jid of ["123@g.us", "status@broadcast", "", "invalid@lid"]) {
    assert.equal(await store.tryPair({ jid, text }), false);
  }
  const jid = "10001@s.whatsapp.net";
  assert.equal(await store.tryPair({ jid, text: "PAIR 00000000" }), false);
  const claims = await Promise.all([store.tryPair({ jid, text }), store.tryPair({ jid: "999@lid", text })]);
  assert.deepEqual(claims, [true, false]);
  assert.deepEqual(await fs.readdir(dir), ["owner.json"]);
  const reloaded = new OwnerStore(options);
  await reloaded.loadFromDisk();
  assert.deepEqual(reloaded.getOwnerJids(), [jid]);
  assert.equal(reloaded.isAllowed({ jid, allowGroups: false }), true);
  assert.equal(await reloaded.tryPair({ jid: "123@lid", text: "PAIR " + reloaded.getPairingCode() }), false);
});

test("corrupt owner state stops startup instead of reopening pairing", async t => {
  const { dir, store } = await setup(t);
  for (const text of ["{", "null", '{"ownerJids":[]}', '{"ownerJids":["123@g.us"]}']) {
    await fs.writeFile(path.join(dir, "owner.json"), text);
    await assert.rejects(store.loadFromDisk(), /Invalid owner.json/);
    assert.deepEqual(store.getOwnerJids(), []);
  }
});

test("existing state cannot be replaced by a competing process", async t => {
  const { dir, store } = await setup(t);
  await store.loadFromDisk();
  const file = path.join(dir, "owner.json");
  const existing = '{"ownerJids":["111@lid"]}';
  await fs.writeFile(file, existing);
  await assert.rejects(store.tryPair({ jid: "222@lid", text: "PAIR " + store.getPairingCode() }));
  assert.equal(store.isPaired(), false);
  assert.equal(await fs.readFile(file, "utf8"), existing);
  assert.deepEqual(await fs.readdir(dir), ["owner.json"]);
});

test("explicit group authorization is separate from direct owner pairing", async t => {
  const { options } = await setup(t);
  const jid = "123-456@g.us";
  const store = new OwnerStore({ ...options, ownerJidsFromEnv: [jid] });
  assert.equal(store.isAllowed({ jid, allowGroups: false }), false);
  assert.equal(store.isAllowed({ jid, allowGroups: true }), true);
  assert.throws(() => new OwnerStore({ ...options, ownerNumbersFromEnv: ["missing"] }));
});

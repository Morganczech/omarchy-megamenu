const assert = require("assert")
const { execFileSync } = require("child_process")
const S = require("../Storage.js")

const raw = `{
  "system": {"icon":"","label":"System"},
  "system.lock": {"icon":"","label":"Lock","action":"omarchy-system-lock"},
  "system.suspend": {"icon":"󰒲","label":"Suspend","when":"false","action":"systemctl suspend"},
  "system.hibernate": {"icon":"󰤁","label":"Hibernate","when":"true","action":"systemctl hibernate"},
  "install.browser.firefox": {"label":"Firefox","disabled":"true","action":"omarchy-install-browser firefox"}
}`

const entries = S.parseOmarchyMenuJsonc(raw)
const suspend = entries.find(function(entry) { return entry.id === "system.suspend" })
const lock = entries.find(function(entry) { return entry.id === "system.lock" })
assert.strictEqual(suspend.when, "false")
assert.strictEqual(suspend.action, "systemctl suspend")
assert.strictEqual(suspend.available, false)
assert.strictEqual(lock.available, true)
assert.strictEqual(S.searchOmarchyMenuEntries(entries, "suspend", 10).length, 0)
assert.ok(S.searchOmarchyMenuEntries(entries, "lock", 10).some(function(row) { return row.menuId === "system.lock" }))

const merged = S.mergeOmarchyMenus(raw, `{
  "system.suspend": {"when":"true"}
}`)
const overridden = merged.find(function(entry) { return entry.id === "system.suspend" })
assert.strictEqual(overridden.when, "true")
assert.strictEqual(overridden.action, "systemctl suspend")
assert.strictEqual(overridden.label, "Suspend")
assert.strictEqual(S.mergeOmarchyMenus("{", raw), null)

const script = S.omarchyGuardScript(entries)
const output = execFileSync("bash", ["-lc", script], { encoding: "utf8" })
const parsed = S.parseOmarchyGuardOutput(output)
assert.strictEqual(parsed.when["system.suspend"], false)
assert.strictEqual(parsed.when["system.hibernate"], true)
assert.strictEqual(parsed.disabled["install.browser.firefox"], true)

const applied = S.applyOmarchyGuardResults(entries, parsed)
assert.strictEqual(S.omarchyEntryAvailable(applied.find(function(entry) { return entry.id === "system.suspend" })), false)
assert.strictEqual(S.omarchyEntryAvailable(applied.find(function(entry) { return entry.id === "system.hibernate" })), true)
assert.strictEqual(S.omarchyEntryAvailable(applied.find(function(entry) { return entry.id === "install.browser.firefox" })), false)
assert.strictEqual(S.omarchyEntryAvailable(applied.find(function(entry) { return entry.id === "system.lock" })), true)
assert.strictEqual(S.searchOmarchyMenuEntries(applied, "hibernate", 10).length, 1)
assert.strictEqual(S.searchOmarchyMenuEntries(applied, "firefox", 10).length, 0)
assert.strictEqual(S.searchOmarchyMenuEntries(S.suspendOmarchyGuards(applied), "hibernate", 10).length, 0)

const helperScript = S.omarchyGuardScript([
  { id: "install.editor.vim", disabled: "omarchy-cmd-present bash" }
])
const helperOut = execFileSync("bash", ["-lc", helperScript], { encoding: "utf8" })
assert.strictEqual(S.parseOmarchyGuardOutput(helperOut).disabled["install.editor.vim"], true)

const broken = S.parseOmarchyMenuJsonc('{"system.suspend":{"label":"Suspend","when":"false\\necho injected","action":"systemctl suspend"}}')
assert.strictEqual(S.omarchyGuardScript(broken), "")
assert.strictEqual(S.omarchyEntryAvailable(broken[0]), false)

console.log("omarchy menu guards ok")

const assert = require("node:assert/strict")
const { parseQuery } = require("../Search.js")

assert.deepEqual(parseQuery("  "), { mode: "global", text: "" })
assert.deepEqual(parseQuery(" code > test "), { mode: "global", text: "code > test" })
assert.deepEqual(parseQuery(" > "), { mode: "commands", text: "" })
assert.deepEqual(parseQuery(" >  terminál "), { mode: "commands", text: "terminál" })

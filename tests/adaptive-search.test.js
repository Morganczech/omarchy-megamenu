const assert = require("node:assert/strict")
const L = require("../Learning.js")
const S = require("../Storage.js")
const {matcher} = require("../Search.js")
const day = 86400000
const start = 1000 * day
const query = "f".repeat(32)
const base = matcher("prohlizec", true)
let rows = []
for (let i = 0; i < 4; i++) rows = L.record(rows, query, "app:zen", start)
let rank = L.personalize(base, rows, query, start)
assert.ok(rank("app:zen","Zen","") > rank("app:firefox","Firefox","webový prohlížeč"))
assert.ok(rank("app:zen","Zen","") < rank("other","Prohlížeč",""))
const later = start + 90 * day
rows = L.record(rows, query, "app:firefox", later)
rank = L.personalize(base, rows, query, later)
assert.ok(rank("app:firefox","Firefox","") > rank("app:zen","Zen",""))
assert.deepEqual(L.read("broken", later), [])
assert.deepEqual(L.read(JSON.stringify(rows), later + 181 * day), [])
assert.equal(L.personalize(base, [], query, later)("app:zen","Zen",""), -1)
for (let i = 0; i < 300; i++) rows = L.record(rows, query, "item:" + i, later)
assert.equal(rows.length, 256)
const data = {items:[
  {id:"old", launchCount:8, lastLaunchedAt:start},
  {id:"new", launchCount:2, lastLaunchedAt:later}
]}
assert.equal(S.frequentItems(data,1,true)[0].id,"new")
assert.equal(S.frequentItems(data,1,false)[0].id,"old")

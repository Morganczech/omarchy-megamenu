const assert = require("node:assert/strict")
const {matcher} = require("../Search.js")
const S = require("../Storage.js")

for (const [q, name] of [["firfx","Firefox"], ["gthb","GitHub"], ["friefox","Firefox"], ["prohlizec","Prohlížeč"], ["vs code","Visual Studio Code"]]) {
  assert.ok(matcher(q, true)("", name, "") >= 0, q)
}
assert.equal(matcher("firfx", false)("", "Firefox", ""), -1)
const entries = [{id:"zen.desktop", name:"Zen Browser"}, {id:"native", name:"Prohlížeč"}]
const rank = matcher("prohlizec", true, {"@app:zen":"prohlizec"})
assert.deepEqual(S.searchDesktopEntries(entries,"prohlizec",{},10,rank).map(x=>x.id), ["native","zen"])
assert.deepEqual(S.searchDesktopEntries(entries,"prohlizec",{zen:true},10,rank).map(x=>x.id), ["native"])
const data = {items:[{id:"1", title:"GitHub"}, {id:"2", title:"Gthb"}]}
assert.deepEqual(S.filterItems(data,"","all","gthb",null,matcher("gthb",true)).map(x=>x.id), ["2","1"])

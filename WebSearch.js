function defaults() {
  return [
    ["dd", "DuckDuckGo", "duckduckgo.com/?q="],
    ["g", "Google", "www.google.com/search?q="],
    ["b", "Brave Search", "search.brave.com/search?q="],
    ["gh", "GitHub", "github.com/search?q="],
    ["yt", "YouTube", "www.youtube.com/results?search_query="],
    ["wiki", "Wikipedia", "en.wikipedia.org/w/index.php?search="],
    ["aw", "ArchWiki", "wiki.archlinux.org/index.php?search="],
    ["aur", "AUR", "aur.archlinux.org/packages?K="],
    ["npm", "npm", "www.npmjs.com/search?q="],
    ["pub", "pub.dev", "pub.dev/packages?q="]
  ].map(function(row) {
    return {alias:row[0], name:row[1], template:"https://" + row[2] + "{query}", enabled:true, icon:"⌕"}
  })
}

function valid(service) {
  if (!service || typeof service.alias !== "string" || !/^[a-z][a-z0-9]{0,15}$/.test(service.alias)) return false
  if (typeof service.name !== "string" || !service.name.trim() || service.name.length > 64) return false
  if (typeof service.icon !== "string" || service.icon.length > 12 || typeof service.enabled !== "boolean") return false
  var url = service.template
  if (typeof url !== "string" || url.length > 2048 || url.split("{query}").length !== 2) return false
  // Fixed HTTPS authority. A query may only be substituted after the first slash.
  return /^https:\/\/(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z0-9-]+\//i.test(url) &&
    !/[\s\\\x00-\x1f\x7f{}]/.test(url.replace("{query}", ""))
}

function read(raw) {
  if (!raw) return defaults()
  try {
    var rows = JSON.parse(raw)
    if (!Array.isArray(rows) || rows.length > 64) return defaults()
    var seen = Object.create(null)
    for (var row of rows) {
      if (!valid(row) || seen[row.alias]) return defaults()
      seen[row.alias] = true
    }
    return rows
  } catch (error) { return defaults() }
}

function results(parsed, services, preferred) {
  var active = services.filter(function(s) { return s.enabled })
  if (parsed.alias) active = active.filter(function(s) { return s.alias === parsed.alias })
  else if (parsed.text) active = [active.find(function(s) { return s.alias === preferred }) || active[0]].filter(Boolean)
  return active.map(function(s) {
    return {entryKind:"web", id:s.alias, name:s.name, icon:s.icon, subtext:"?" + s.alias + " " + parsed.text}
  })
}

function launchArgs(service, query, browserId, browsers) {
  if (!valid(service) || !service.enabled || !query || query.length > 2048) return []
  var url
  try { url = service.template.replace("{query}", encodeURIComponent(query)) } catch (error) { return [] }
  if (browserId && /^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$/.test(browserId) &&
      browsers.some(function(b) { return b.id === browserId })) return ["gtk-launch", browserId + ".desktop", url]
  return ["xdg-open", url]
}

if (typeof module !== "undefined") module.exports = {defaults, valid, read, results, launchArgs}

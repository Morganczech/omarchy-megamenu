function parseQuery(value) {
  var text = String(value || "").trim()
  if (text.charAt(0) === "#") return {mode:"notes", text:text.slice(1).trim()}
  if (text.charAt(0) === "?") {
    var parts = /^\?([^\s]*)(?:\s+([\s\S]*))?$/.exec(text)
    return { mode: "web", alias: parts[1].toLowerCase(), text: parts[2] || "" }
  }
  if (text.charAt(0) === ">") {
    return { mode: "commands", text: text.slice(1).trim() }
  }
  return { mode: "global", text: text }
}

function normalize(value) {
  return String(value || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "")
    .toLowerCase().trim().replace(/\s+/g, " ")
}

// Restrict approximate matches to short title words. URLs, commands and
// descriptions are searchable literally but cannot supply a fuzzy match.
function approximate(term, word) {
  if (term.length < 2 || term.length > 48 || word.length > 64) return false
  var i = 0
  for (var j = 0; j < word.length && i < term.length; j++)
    if (word[j] === term[i]) i++
  if (i === term.length && word.length <= term.length * 3) return true
  if (term.length < 4 || Math.abs(term.length - word.length) > 1) return false
  i = 0
  while (i < term.length && term[i] === word[i]) i++
  if (term.length < word.length) return term.slice(i) === word.slice(i + 1)
  if (term.length > word.length) return term.slice(i + 1) === word.slice(i)
  return term.slice(i + 1) === word.slice(i + 1) ||
    (term[i] === word[i + 1] && term[i + 1] === word[i] && term.slice(i + 2) === word.slice(i + 2))
}

function matcher(query, fuzzy, aliases) {
  var q = normalize(query)
  var terms = q.split(" ")
  return function(key, name, metadata) {
    if (!q) return 0
    var title = normalize(name)
    if (title === q) return 100
    if (aliases && aliases["@" + key] === q) return 95
    if (title.indexOf(q) === 0) return 85
    if (title.indexOf(q) >= 0) return 75
    var haystack = title + " " + normalize(metadata)
    if (haystack.indexOf(q) >= 0) return 65
    var words
    var score = 55
    for (var i = 0; i < terms.length; i++) {
      if (haystack.indexOf(terms[i]) >= 0) continue
      if (!fuzzy || terms.length > 12) return -1
      if (!words) words = title.slice(0, 256).split(/[^\p{L}\p{N}]+/u)
      var found = false
      for (var j = 0; j < words.length; j++) {
        if (approximate(terms[i], words[j])) { found = true; break }
      }
      if (!found) return -1
      score = 30
    }
    return score
  }
}

function rankNotes(rows, rank) {
  var hits = []
  for (var i = 0; i < rows.length; i++) {
    var row = rows[i]
    var filename = row.path.slice(row.path.lastIndexOf("/") + 1)
    var score = rank("note:" + row.path, row.title, filename + " " + (row.badgeText || ""))
    if (score >= 0) hits.push({row: row, score: score})
  }
  hits.sort(function(a,b) { return b.score - a.score })
  return hits.map(function(hit) { return hit.row })
}

if (typeof module !== "undefined") module.exports = { parseQuery, normalize, matcher }

// Exponentially weighted confirmations, with a 30-day half-life.
var day = 86400000
function weight(row, now) {
  return row.strength * Math.pow(0.5, Math.max(0, now - row.at) / (30 * day))
}

function read(raw, now) {
  try {
    var rows = JSON.parse(raw)
    if (!Array.isArray(rows)) return []
    return rows.slice(0, 256).filter(function(row) {
      return row && /^[0-9a-f]{32}$/.test(row.query) &&
        typeof row.key === "string" && row.key.length <= 2048 &&
        Number.isFinite(row.strength) && row.strength > 0 && row.strength <= 64 &&
        Number.isFinite(row.at) && row.at <= now && now - row.at < 180 * day
    })
  } catch (error) { return [] }
}

function record(rows, query, key, now) {
  var strength = 1
  var others = rows.filter(function(row) {
    if (row.query !== query || row.key !== key) return true
    strength = Math.min(64, 1 + weight(row, now))
    return false
  })
  return [{query: query, key: key, at: now, strength: strength}].concat(others.slice(0, 255))
}

function personalize(base, rows, query, now) {
  var boosts = Object.create(null)
  for (var row of rows) {
    if (row.query === query) boosts[row.key] = weight(row, now)
  }
  return function(key, name, metadata) {
    var score = base(key, name, metadata)
    var boost = boosts[key]
    if (!(boost > 0.1) || score >= 95) return score
    return Math.max(score, 85 + 9 * boost / (1 + boost))
  }
}

if (typeof module !== "undefined") module.exports = {read, record, personalize}

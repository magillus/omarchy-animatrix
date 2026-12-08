.pragma library

var BRIGHTNESS_LEVELS = ["off", "low", "med", "high"]
var CATEGORY_ORDER = ["all", "mine", "rog", "gaming", "music", "trend", "festive", "custom", "gu604"]

function sanitizePlainText(value, maxLen) {
  var text = String(value === undefined || value === null ? "" : value)
  text = text.replace(/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/g, "")
  text = text.replace(/</g, "\u2039").replace(/>/g, "\u203A")
  if (maxLen && text.length > maxLen) {
    text = text.slice(0, maxLen - 1) + "…"
  }
  return text
}

function buildCategories(items) {
  var present = {}
  var list = Array.isArray(items) ? items : []
  for (var i = 0; i < list.length; i++) {
    var cat = String(list[i].category || "")
    if (cat !== "") present[cat] = true
  }
  var result = ["all", "mine"]
  for (var j = 0; j < CATEGORY_ORDER.length; j++) {
    var key = CATEGORY_ORDER[j]
    if (key === "all" || key === "mine") continue
    if (present[key]) result.push(key)
  }
  for (var extra in present) {
    if (result.indexOf(extra) === -1) result.push(extra)
  }
  return result
}

function filterItems(items, category, query) {
  var list = Array.isArray(items) ? items : []
  var cat = String(category || "all")
  var q = String(query || "").trim().toLowerCase()
  var out = []
  for (var i = 0; i < list.length; i++) {
    var item = list[i]
    if (!item || typeof item !== "object") continue
    if (cat !== "all" && String(item.category || "") !== cat) continue
    if (q !== "") {
      var hay = (
        String(item.name || "") + " " +
        String(item.fileName || "") + " " +
        String(item.category || "")
      ).toLowerCase()
      if (hay.indexOf(q) === -1) continue
    }
    out.push(item)
  }
  return out
}

function categoryLabelKey(cat) {
  var known = {
    all: "category.all",
    mine: "category.mine",
    rog: "category.rog",
    gaming: "category.gaming",
    music: "category.music",
    trend: "category.trend",
    festive: "category.festive",
    custom: "category.custom",
    gu604: "category.gu604"
  }
  return known[cat] || ""
}

function brightnessLabelKey(level) {
  var known = {
    off: "brightness.off",
    low: "brightness.low",
    med: "brightness.med",
    high: "brightness.high"
  }
  return known[level] || "brightness.med"
}

function formatBuiltinName(raw) {
  var text = String(raw || "")
  return text.replace(/([a-z])([A-Z])/g, "$1 $2").trim()
}

function radToDeg(rad) {
  var n = Number(rad)
  if (!isFinite(n)) return 0
  return Math.round(n * 180 / Math.PI)
}

function degToRad(deg) {
  var n = Number(deg)
  if (!isFinite(n)) return 0
  return Math.round((n * Math.PI / 180) * 1000) / 1000
}

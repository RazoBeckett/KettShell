.pragma library

function homeDir(envHome, envUser) {
  let h = (envHome || "").trim().replace(/\/+$/, "")
  if (h.length > 0) return h
  let u = (envUser || "").trim()
  return u.length > 0 ? "/home/" + u : ""
}

// Returns an absolute path, or "" if it cannot be resolved.
function normalize(raw, home) {
  let p = (raw || "").trim()
  if (p.length === 0) return ""

  if (
    p.length >= 2 &&
    ((p[0] === '"' && p[p.length - 1] === '"') ||
      (p[0] === "'" && p[p.length - 1] === "'"))
  ) {
    p = p.slice(1, -1).trim()
  }

  if (p.indexOf("file://") === 0) {
    p = p.slice(7)
    try {
      p = decodeURIComponent(p)
    } catch (e) {}
  }

  // Terminal-style escaped spaces from drag-and-drop or copy/paste.
  p = p.replace(/\\ /g, " ")

  let m = p.match(/^(~|\$HOME|\$\{HOME\})(\/.*)?$/)
  if (m) {
    if (!home) return ""
    p = home + (m[2] || "")
  } else if (p[0] !== "/") {
    if (!home) return ""
    p = home + "/" + p
  }

  p = p.replace(/\/{2,}/g, "/")
  if (p.length > 1) p = p.replace(/\/+$/, "")
  return p
}

function toFileUrl(absPath) {
  if (!absPath) return ""
  return "file://" + absPath.split("/").map(encodeURIComponent).join("/")
}

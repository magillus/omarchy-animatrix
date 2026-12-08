import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root

  property var settings: ({})

  readonly property string ctlPath: decodeURIComponent(String(Qt.resolvedUrl("bin/animatrix-ctl")).replace(/^file:\/\//, ""))

  property bool installed: true
  property bool available: false
  property bool displayEnabled: false
  property int _desiredDisplay: -1
  readonly property bool activeDisplay: _desiredDisplay === -1 ? displayEnabled : (_desiredDisplay === 1)

  property string brightness: "med"
  property int brightnessIndex: 2
  property bool builtinsEnabled: true
  property bool offWhenUnplugged: true
  property bool offWhenSuspended: true
  property bool offWhenLidClosed: true
  property var builtinAnimations: ({
    boot: "GlitchConstruction",
    awake: "BinaryBannerScroll",
    sleep: "BannerSwipe",
    shutdown: "GlitchOut"
  })
  property var builtinChoices: ({
    boot: ["GlitchConstruction", "StaticEmergence"],
    awake: ["BinaryBannerScroll", "RogLogoGlitch"],
    sleep: ["BannerSwipe", "Starfield"],
    shutdown: ["GlitchOut", "SeeYa"]
  })

  property string activePath: ""
  property string activeName: ""
  property string activeMode: "builtin"
  property string activeKind: "builtin"
  property real mediaScale: 1.0
  property real angle: 0.0
  property real xPos: 0.0
  property real yPos: 0.0
  property real mediaBright: 1.0
  property bool playerRunning: false
  property string userDir: ""

  property var items: []
  property bool itemsLoaded: false
  property string _itemsSig: "[]"
  property string lastError: ""

  readonly property bool busy: statusProc.running || listProc.running || actionProc.running || pickProc.running
  readonly property bool autoRestore: {
    var v = settings ? settings.autoRestore : undefined
    return v === undefined || v === null ? true : (v === true)
  }

  property var _queuedAction: null
  property bool _restoredOnce: false

  function _applyStatusPayload(raw) {
    var trimmed = String(raw || "").trim()
    if (trimmed === "") return
    try {
      var data = JSON.parse(trimmed)
      if (!data || typeof data !== "object") return
      if (data.installed !== undefined) installed = !!data.installed
      if (data.available !== undefined) available = !!data.available
      if (data.displayEnabled !== undefined) {
        displayEnabled = !!data.displayEnabled
        _desiredDisplay = -1
      }
      if (data.brightness !== undefined) brightness = String(data.brightness)
      if (data.brightnessIndex !== undefined) brightnessIndex = Number(data.brightnessIndex)
      if (data.builtinsEnabled !== undefined) builtinsEnabled = !!data.builtinsEnabled
      if (data.offWhenUnplugged !== undefined) offWhenUnplugged = !!data.offWhenUnplugged
      if (data.offWhenSuspended !== undefined) offWhenSuspended = !!data.offWhenSuspended
      if (data.offWhenLidClosed !== undefined) offWhenLidClosed = !!data.offWhenLidClosed
      if (data.builtinAnimations && typeof data.builtinAnimations === "object") builtinAnimations = data.builtinAnimations
      if (data.builtinChoices && typeof data.builtinChoices === "object") builtinChoices = data.builtinChoices
      if (data.activePath !== undefined) activePath = String(data.activePath || "")
      if (data.activeName !== undefined) activeName = String(data.activeName || "")
      if (data.activeMode !== undefined) activeMode = String(data.activeMode || "builtin")
      if (data.activeKind !== undefined) activeKind = String(data.activeKind || "builtin")
      if (data.scale !== undefined) mediaScale = Number(data.scale)
      if (data.angle !== undefined) angle = Number(data.angle)
      if (data.xPos !== undefined) xPos = Number(data.xPos)
      if (data.yPos !== undefined) yPos = Number(data.yPos)
      if (data.mediaBright !== undefined) mediaBright = Number(data.mediaBright)
      if (data.playerRunning !== undefined) playerRunning = !!data.playerRunning
      if (data.userDir !== undefined) userDir = String(data.userDir || "")
      if (data.ok === false && data.error) {
        lastError = String(data.error)
      } else if (data.available === false && data.error) {
        lastError = String(data.error)
      } else {
        lastError = ""
      }
    } catch (e) {
      lastError = "Failed to parse animatrix-ctl output"
    }
  }

  function _applyListPayload(raw) {
    var trimmed = String(raw || "").trim()
    if (trimmed === "") return
    try {
      var data = JSON.parse(trimmed)
      if (!data || typeof data !== "object") return
      if (data.userDir) userDir = String(data.userDir)
      var next = Array.isArray(data.items) ? data.items : []
      var sig = JSON.stringify(next)
      if (sig !== _itemsSig) {
        _itemsSig = sig
        items = next
      }
      itemsLoaded = true
    } catch (e) {
      // Preserve last known catalog on transient parse errors.
    }
  }

  function refreshStatus() {
    if (statusProc.running) return
    statusProc.command = [ctlPath, "status"]
    statusProc.running = true
  }

  function refreshList() {
    if (listProc.running) return
    listProc.command = [ctlPath, "list"]
    listProc.running = true
  }

  function refreshAll() {
    refreshStatus()
    refreshList()
  }

  function _runAction(args, refreshListAfter) {
    var payload = { args: [ctlPath].concat(args), refreshListAfter: !!refreshListAfter }
    if (actionProc.running) {
      _queuedAction = payload
      return
    }
    actionProc._refreshListAfter = payload.refreshListAfter
    actionProc.command = payload.args
    actionProc.running = true
  }

  function toggleDisplay() {
    var nextOn = !activeDisplay
    _desiredDisplay = nextOn ? 1 : 0
    _runAction(["display", nextOn ? "on" : "off"], false)
  }

  function setDisplay(on) {
    _desiredDisplay = on ? 1 : 0
    _runAction(["display", on ? "on" : "off"], false)
  }

  function setBrightness(level) {
    brightness = level
    _runAction(["brightness", String(level)], false)
  }

  function applyMedia(path, mode, scaleVal, angleVal, brightVal) {
    if (!path) return
    var m = mode || "auto"
    var s = scaleVal !== undefined ? scaleVal : mediaScale
    var a = angleVal !== undefined ? angleVal : angle
    var b = brightVal !== undefined ? brightVal : mediaBright
    _desiredDisplay = 1
    _runAction([
      "apply", String(path),
      "--mode", String(m),
      "--scale", String(s),
      "--angle", String(a),
      "--bright", String(b)
    ], false)
  }

  function nextAnimation(category) {
    var args = ["next"]
    if (category && category !== "all") {
      args.push("--category")
      args.push(String(category))
    }
    _desiredDisplay = 1
    _runAction(args, false)
  }

  function prevAnimation(category) {
    var args = ["prev"]
    if (category && category !== "all") {
      args.push("--category")
      args.push(String(category))
    }
    _desiredDisplay = 1
    _runAction(args, false)
  }

  function enableBuiltins(on) {
    _runAction(["builtins", on ? "on" : "off"], false)
  }

  function setBuiltins(boot, awake, sleep, shutdown) {
    _desiredDisplay = 1
    _runAction([
      "set-builtins",
      "--boot", String(boot),
      "--awake", String(awake),
      "--sleep", String(sleep),
      "--shutdown", String(shutdown)
    ], false)
  }

  function setPowerFlag(flag, on) {
    if (flag === "unplugged") offWhenUnplugged = !!on
    else if (flag === "suspended") offWhenSuspended = !!on
    else if (flag === "lid") offWhenLidClosed = !!on
    _runAction(["power-flag", String(flag), on ? "on" : "off"], false)
  }

  function clearMatrix() {
    _runAction(["clear"], false)
  }

  function deleteUserAsset(path) {
    if (!path) return
    _runAction(["delete-user", String(path)], true)
  }

  function openUserFolder() {
    Quickshell.execDetached([ctlPath, "open-folder"])
  }

  function pickAndImport() {
    if (pickProc.running) return
    pickProc.command = [ctlPath, "pick"]
    pickProc.running = true
  }

  function restoreOnStartup() {
    if (_restoredOnce) return
    _restoredOnce = true
    if (autoRestore) {
      _runAction(["restore"], false)
    } else {
      refreshStatus()
    }
    refreshList()
  }

  Component.onCompleted: {
    Qt.callLater(function() { root.restoreOnStartup() })
  }

  Process {
    id: statusProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._applyStatusPayload(text)
    }
  }

  Process {
    id: listProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._applyListPayload(text)
    }
  }

  Process {
    id: actionProc
    property bool _refreshListAfter: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._applyStatusPayload(text)
    }
    onExited: {
      var shouldRefreshList = actionProc._refreshListAfter
      actionProc._refreshListAfter = false
      if (shouldRefreshList) root.refreshList()
      if (root._queuedAction) {
        var next = root._queuedAction
        root._queuedAction = null
        actionProc._refreshListAfter = next.refreshListAfter
        actionProc.command = next.args
        actionProc.running = true
      }
    }
  }

  Process {
    id: pickProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._applyStatusPayload(text)
    }
    onExited: {
      root.refreshList()
    }
  }
}

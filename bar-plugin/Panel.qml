import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root

  // ------------------------------------------------------------------ theme
  property string activeThemeName: ""
  readonly property bool isGridlineTheme: activeThemeName.indexOf("gridline") === 0
  readonly property string variantLabel: {
    if (activeThemeName === "gridline-crimson") return "Crimson"
    if (activeThemeName === "gridline-solar") return "Solar"
    return "Cyan"
  }

  visible: root.isGridlineTheme
  implicitWidth: root.isGridlineTheme ? button.implicitWidth : 0
  implicitHeight: root.isGridlineTheme ? button.implicitHeight : 0

  onIsGridlineThemeChanged: {
    if (!isGridlineTheme && opened) close()
  }

  // ------------------------------------------------------------------ state
  // Motion
  property real lapSeconds: 11.0
  property int sparkCount: 1
  property int direction: 1
  property int fps: 60
  property bool activeOnly: true
  property real inactiveOpacity: 0.30
  property bool hideFullscreen: true

  // Glow
  property bool glowEnabled: true
  property real glowRadius: 10.0
  property real glowIntensity: 0.45
  property real glowLength: 0.14
  property int glowLayers: 4

  // Comet
  property real sparkOpacity: 1.0
  property real tailFraction: 0.18
  property real tailFalloff: 1.85
  property real headLength: 8.0
  property int segments: 48

  // Preserved optional user color overrides from gridline-spark.conf
  property string customColor: ""
  property string customSecondaryColor: ""
  property string customHeadColor: ""

  // UI & mute memory
  property real savedOpacity: 1.0
  property int activeTab: 0
  readonly property bool sparkEnabled: sparkOpacity > 0.01

  // Subprocess coalescing
  property string _pendingLua: ""
  property string _pendingSaveText: ""
  property bool _suppressFileReload: false

  readonly property string _confPath: Quickshell.env("HOME") + "/.config/omarchy/gridline-spark.conf"
  readonly property string _themePath: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme.name"

  readonly property var _presets: [
    { id: "subtle",   label: "Subtle",   lap: 16.0, glowRadius: 6.0,  glowIntensity: 0.25, tailFraction: 0.12, sparkCount: 1 },
    { id: "balanced", label: "Balanced", lap: 11.0, glowRadius: 10.0, glowIntensity: 0.45, tailFraction: 0.18, sparkCount: 1 },
    { id: "twin",     label: "Twin",     lap: 13.0, glowRadius: 10.0, glowIntensity: 0.45, tailFraction: 0.16, sparkCount: 2 },
    { id: "pulse",    label: "Pulse",    lap: 5.5,  glowRadius: 16.0, glowIntensity: 0.75, tailFraction: 0.26, sparkCount: 1 }
  ]

  function near(a, b, eps) {
    return Math.abs(a - b) <= (eps || 0.011)
  }

  function presetMatches(p) {
    return near(root.lapSeconds, p.lap, 0.06)
      && near(root.glowRadius, p.glowRadius, 0.2)
      && near(root.glowIntensity, p.glowIntensity, 0.02)
      && near(root.tailFraction, p.tailFraction, 0.015)
      && root.sparkCount === p.sparkCount
  }

  function parseBool(raw, fallback) {
    var s = String(raw || "").trim().toLowerCase()
    if (s === "true" || s === "1" || s === "yes" || s === "on") return true
    if (s === "false" || s === "0" || s === "no" || s === "off") return false
    return fallback
  }

  function loadDefaults() {
    lapSeconds = 11.0
    sparkCount = 1
    direction = 1
    fps = 60
    activeOnly = true
    inactiveOpacity = 0.30
    hideFullscreen = true

    glowEnabled = true
    glowRadius = 10.0
    glowIntensity = 0.45
    glowLength = 0.14
    glowLayers = 4

    sparkOpacity = 1.0
    savedOpacity = 1.0
    tailFraction = 0.18
    tailFalloff = 1.85
    headLength = 8.0
    segments = 48
  }

  function parseConfigText(raw) {
    // Reset to compiled defaults before applying keys present in file
    loadDefaults()
    customColor = ""
    customSecondaryColor = ""
    customHeadColor = ""

    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i]
      var hashIdx = line.indexOf("#")
      if (hashIdx >= 0) line = line.slice(0, hashIdx)
      line = line.trim()
      if (!line) continue
      var eqIdx = line.indexOf("=")
      if (eqIdx < 0) continue

      var key = line.slice(0, eqIdx).trim()
      var val = line.slice(eqIdx + 1).trim()
      if (!key || !val) continue

      var num = Number(val)
      if (key === "lap_seconds" && isFinite(num)) lapSeconds = Util.clamp(num, 1.0, 30.0)
      else if (key === "spark_count" && isFinite(num)) sparkCount = Math.round(Util.clamp(num, 1, 4))
      else if (key === "direction" && isFinite(num)) direction = num < 0 ? -1 : 1
      else if (key === "fps" && isFinite(num)) fps = Math.round(Util.clamp(num, 15, 144))
      else if (key === "active_only") activeOnly = parseBool(val, true)
      else if (key === "inactive_opacity" && isFinite(num)) inactiveOpacity = Util.clamp(num, 0.0, 1.0)
      else if (key === "hide_fullscreen") hideFullscreen = parseBool(val, true)
      else if (key === "glow_enabled") glowEnabled = parseBool(val, true)
      else if (key === "glow_radius" && isFinite(num)) glowRadius = Util.clamp(num, 0.0, 24.0)
      else if (key === "glow_intensity" && isFinite(num)) glowIntensity = Util.clamp(num, 0.0, 1.0)
      else if (key === "glow_length" && isFinite(num)) glowLength = Util.clamp(num, 0.02, 0.50)
      else if (key === "glow_layers" && isFinite(num)) glowLayers = Math.round(Util.clamp(num, 1, 6))
      else if (key === "opacity" && isFinite(num)) {
        sparkOpacity = Util.clamp(num, 0.0, 1.0)
        if (sparkOpacity > 0.01) savedOpacity = sparkOpacity
      }
      else if (key === "tail_fraction" && isFinite(num)) tailFraction = Util.clamp(num, 0.02, 0.85)
      else if (key === "tail_falloff" && isFinite(num)) tailFalloff = Util.clamp(num, 0.5, 5.0)
      else if (key === "head_length" && isFinite(num)) headLength = Util.clamp(num, 2.0, 40.0)
      else if (key === "segments" && isFinite(num)) segments = Math.round(Util.clamp(num, 16, 96))
      else if (key === "color" && /^(0[xX][0-9a-fA-F]{6}|#[0-9a-fA-F]{6})$/.test(val)) customColor = val
      else if (key === "secondary_color" && /^(0[xX][0-9a-fA-F]{6}|#[0-9a-fA-F]{6})$/.test(val)) customSecondaryColor = val
      else if (key === "head_color" && /^(0[xX][0-9a-fA-F]{6}|#[0-9a-fA-F]{6})$/.test(val)) customHeadColor = val
    }
  }

  function fmtFloat(n, decimals) {
    return Number(n).toFixed(decimals)
  }

  function buildHyprlandLua() {
    return "hl.config({ plugin = { gridline_spark = { "
      + "lap_seconds = " + fmtFloat(lapSeconds, 2) + ", "
      + "direction = " + direction + ", "
      + "spark_count = " + sparkCount + ", "
      + "fps = " + fps + ", "
      + "opacity = " + fmtFloat(sparkOpacity, 2) + ", "
      + "tail_fraction = " + fmtFloat(tailFraction, 2) + ", "
      + "tail_falloff = " + fmtFloat(tailFalloff, 2) + ", "
      + "head_length = " + fmtFloat(headLength, 1) + ", "
      + "segments = " + segments + ", "
      + "glow_enabled = " + (glowEnabled ? "true" : "false") + ", "
      + "glow_radius = " + fmtFloat(glowRadius, 1) + ", "
      + "glow_intensity = " + fmtFloat(glowIntensity, 2) + ", "
      + "glow_length = " + fmtFloat(glowLength, 2) + ", "
      + "glow_layers = " + glowLayers + ", "
      + "active_only = " + (activeOnly ? "true" : "false") + ", "
      + "inactive_opacity = " + fmtFloat(inactiveOpacity, 2) + ", "
      + "hide_fullscreen = " + (hideFullscreen ? "true" : "false")
      + " } } })"
  }

  function buildConfigText() {
    var out = [
      "# Gridline Spark — Managed by Gridline Spark bar widget",
      "# Motion",
      "lap_seconds = " + fmtFloat(lapSeconds, 2),
      "direction = " + direction,
      "spark_count = " + sparkCount,
      "fps = " + fps,
      "active_only = " + (activeOnly ? "true" : "false"),
      "inactive_opacity = " + fmtFloat(inactiveOpacity, 2),
      "hide_fullscreen = " + (hideFullscreen ? "true" : "false"),
      "",
      "# Glow",
      "glow_enabled = " + (glowEnabled ? "true" : "false"),
      "glow_radius = " + fmtFloat(glowRadius, 1),
      "glow_intensity = " + fmtFloat(glowIntensity, 2),
      "glow_length = " + fmtFloat(glowLength, 2),
      "glow_layers = " + glowLayers,
      "",
      "# Comet",
      "opacity = " + fmtFloat(sparkOpacity, 2),
      "tail_fraction = " + fmtFloat(tailFraction, 2),
      "tail_falloff = " + fmtFloat(tailFalloff, 2),
      "head_length = " + fmtFloat(headLength, 1),
      "segments = " + segments
    ]
    if (customColor || customSecondaryColor || customHeadColor) {
      out.push("")
      out.push("# Custom Color Overrides")
      if (customColor) out.push("color = " + customColor)
      if (customSecondaryColor) out.push("secondary_color = " + customSecondaryColor)
      if (customHeadColor) out.push("head_color = " + customHeadColor)
    }
    return out.join("\n") + "\n"
  }

  function pushLiveHyprland() {
    var lua = buildHyprlandLua()
    if (hyprProc.running) {
      _pendingLua = lua
      return
    }
    hyprProc.command = ["hyprctl", "eval", lua]
    hyprProc.running = true
  }

  function saveConfig() {
    pushLiveHyprland()
    var text = buildConfigText()
    if (saveProc.running) {
      _pendingSaveText = text
      return
    }
    _suppressFileReload = true
    suppressTimer.restart()
    saveProc.command = [
      "bash", "-c",
      'mkdir -p "$(dirname "$1")" && tmp="${1}.tmp.$$" && printf "%s" "$2" > "$tmp" && mv -f "$tmp" "$1"',
      "bash",
      _confPath,
      text
    ]
    saveProc.running = true
  }

  function toggleSpark() {
    if (sparkOpacity > 0.01) {
      savedOpacity = sparkOpacity
      sparkOpacity = 0.0
    } else {
      sparkOpacity = savedOpacity > 0.01 ? savedOpacity : 1.0
    }
    saveConfig()
  }

  function applyPreset(preset) {
    lapSeconds = preset.lap
    glowRadius = preset.glowRadius
    glowIntensity = preset.glowIntensity
    tailFraction = preset.tailFraction
    sparkCount = preset.sparkCount
    if (sparkOpacity <= 0.01) {
      sparkOpacity = savedOpacity > 0.01 ? savedOpacity : 1.0
    }
    saveConfig()
  }

  function resetToDefaults() {
    loadDefaults()
    saveConfig()
  }

  // ------------------------------------------------------------------ I/O
  FileView {
    id: themeNameFile
    path: root._themePath
    watchChanges: true
    printErrors: false
    onLoaded: root.activeThemeName = String(text() || "").trim()
    onFileChanged: reload()
    onLoadFailed: root.activeThemeName = ""
  }

  FileView {
    id: configFile
    path: root._confPath
    watchChanges: true
    printErrors: false
    onLoaded: {
      if (root._suppressFileReload) return
      root.parseConfigText(text())
    }
    onFileChanged: {
      if (!root._suppressFileReload) reload()
    }
    onLoadFailed: {
      // No user config yet; keep compiled defaults.
    }
  }

  Timer {
    id: suppressTimer
    interval: 400
    onTriggered: root._suppressFileReload = false
  }

  Process {
    id: hyprProc
    onExited: {
      if (root._pendingLua !== "") {
        var next = root._pendingLua
        root._pendingLua = ""
        hyprProc.command = ["hyprctl", "eval", next]
        hyprProc.running = true
      }
    }
  }

  Process {
    id: saveProc
    onExited: {
      if (root._pendingSaveText !== "") {
        var next = root._pendingSaveText
        root._pendingSaveText = ""
        root._suppressFileReload = true
        suppressTimer.restart()
        saveProc.command = [
          "bash", "-c",
          'mkdir -p "$(dirname "$1")" && tmp="${1}.tmp.$$" && printf "%s" "$2" > "$tmp" && mv -f "$tmp" "$1"',
          "bash",
          root._confPath,
          next
        ]
        saveProc.running = true
      }
    }
  }

  // ------------------------------------------------------------------ bar button
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    active: root.opened
    tooltipText: root.sparkEnabled
      ? ("Gridline Spark (" + root.variantLabel + ") · Right-click to mute")
      : ("Gridline Spark (Muted) · Right-click to enable")
    iconComponent: Component {
      SparkIcon {
        iconSize: button.visualIconSize
        frameColor: root.barForeground
        accentColor: Commons.Color.accent
        sparkActive: root.sparkEnabled
      }
    }
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.toggleSpark()
      else if (buttonCode === Qt.LeftButton) root.toggle()
    }
  }

  // ------------------------------------------------------------------ popover
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(340))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(520))

    content: PanelKeyCatcher {
      id: keyCatcher
      implicitHeight: mainCol.implicitHeight
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) {
        root.activeTab = (root.activeTab + direction + 3) % 3
      }

      Column {
        id: mainCol
        width: parent.width
        spacing: Style.space(10)

        // ---- Header ----
        Item {
          width: parent.width
          implicitHeight: Math.max(headerLeft.implicitHeight, headerRight.implicitHeight)

          Row {
            id: headerLeft
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)

            SparkIcon {
              anchors.verticalCenter: parent.verticalCenter
              iconSize: Style.space(18)
              frameColor: Commons.Color.popups.text
              accentColor: Commons.Color.accent
              sparkActive: root.sparkEnabled
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Gridline Spark"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
              color: Commons.Color.popups.text
            }

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              radius: Style.cornerRadius > 0 ? Math.min(Style.cornerRadius, Style.space(4)) : 0
              color: Util.alpha(Commons.Color.accent, 0.16)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.42)
              implicitWidth: variantText.implicitWidth + Style.space(10)
              implicitHeight: variantText.implicitHeight + Style.space(4)

              Text {
                id: variantText
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: root.variantLabel
                font.family: root.bar ? root.bar.fontFamily : Style.font.family
                font.pixelSize: Style.font.caption
                font.bold: true
                color: Commons.Color.accent
              }
            }
          }

          Row {
            id: headerRight
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(6)

            Button {
              anchors.verticalCenter: parent.verticalCenter
              text: "Reset"
              tooltipText: "Restore default Spark tuning"
              bordered: true
              fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
              fontSize: Style.font.caption
              horizontalPadding: Style.space(7)
              verticalPadding: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              onClicked: root.resetToDefaults()
            }

            ToggleSwitch {
              anchors.verticalCenter: parent.verticalCenter
              checked: root.sparkEnabled
              trackHeight: Style.space(18)
              cursorPad: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              onToggled: root.toggleSpark()
            }
          }
        }

        // ---- Quick Presets Row ----
        Row {
          id: presetRow
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: root._presets
            delegate: Button {
              required property var modelData
              width: (presetRow.width - presetRow.spacing * 3) / 4
              text: modelData.label
              bordered: true
              selected: root.sparkEnabled && root.presetMatches(modelData)
              fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
              fontSize: Style.font.bodySmall
              horizontalPadding: Style.space(4)
              verticalPadding: Style.space(5)
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              onClicked: root.applyPreset(modelData)
            }
          }
        }

        PanelSeparator {
          width: parent.width
          foreground: Commons.Color.popups.text
        }

        // ---- 3-Tab Bar ----
        Row {
          id: tabRow
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: ["Motion", "Glow", "Comet"]
            delegate: Button {
              required property string modelData
              required property int index
              width: (tabRow.width - tabRow.spacing * 2) / 3
              text: modelData
              selected: root.activeTab === index
              bordered: true
              fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
              fontSize: Style.font.bodySmall
              horizontalPadding: Style.space(6)
              verticalPadding: Style.space(5)
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              onClicked: root.activeTab = index
            }
          }
        }

        // ---- Tab 0: Motion ----
        Column {
          visible: root.activeTab === 0
          width: parent.width
          spacing: Style.space(9)

          SliderRow {
            bar: root.bar
            label: "Speed"
            valueText: root.lapSeconds.toFixed(1) + "s / lap"
            value: root.lapSeconds
            minimum: 1.0
            maximum: 30.0
            step: 0.5
            onValueEdited: function(v) { root.lapSeconds = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.lapSeconds = v; root.saveConfig() }
          }

          // Runners (1 | 2 | 3 | 4)
          Item {
            width: parent.width
            implicitHeight: Math.max(runnersLabel.implicitHeight, runnersRow.implicitHeight)

            Text {
              id: runnersLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Runners"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            Row {
              id: runnersRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              Repeater {
                model: [1, 2, 3, 4]
                delegate: Button {
                  required property int modelData
                  text: String(modelData)
                  bordered: true
                  selected: root.sparkCount === modelData
                  fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                  fontSize: Style.font.bodySmall
                  horizontalPadding: Style.space(9)
                  verticalPadding: Style.space(3)
                  foreground: Commons.Color.popups.text
                  accent: Commons.Color.accent
                  onClicked: { root.sparkCount = modelData; root.saveConfig() }
                }
              }
            }
          }

          // Direction (↻ CW | ↺ CCW)
          Item {
            width: parent.width
            implicitHeight: Math.max(dirLabel.implicitHeight, dirRow.implicitHeight)

            Text {
              id: dirLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Direction"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            Row {
              id: dirRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              Button {
                text: "↻ CW"
                bordered: true
                selected: root.direction >= 0
                fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                fontSize: Style.font.bodySmall
                horizontalPadding: Style.space(9)
                verticalPadding: Style.space(3)
                foreground: Commons.Color.popups.text
                accent: Commons.Color.accent
                onClicked: { root.direction = 1; root.saveConfig() }
              }

              Button {
                text: "↺ CCW"
                bordered: true
                selected: root.direction < 0
                fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                fontSize: Style.font.bodySmall
                horizontalPadding: Style.space(9)
                verticalPadding: Style.space(3)
                foreground: Commons.Color.popups.text
                accent: Commons.Color.accent
                onClicked: { root.direction = -1; root.saveConfig() }
              }
            }
          }

          // FPS (30 | 60 | 120)
          Item {
            width: parent.width
            implicitHeight: Math.max(fpsLabel.implicitHeight, fpsRow.implicitHeight)

            Text {
              id: fpsLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "FPS"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            Row {
              id: fpsRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              Repeater {
                model: [30, 60, 120]
                delegate: Button {
                  required property int modelData
                  text: String(modelData)
                  bordered: true
                  selected: root.fps === modelData
                  fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                  fontSize: Style.font.bodySmall
                  horizontalPadding: Style.space(9)
                  verticalPadding: Style.space(3)
                  foreground: Commons.Color.popups.text
                  accent: Commons.Color.accent
                  onClicked: { root.fps = modelData; root.saveConfig() }
                }
              }
            }
          }

          PanelSeparator {
            width: parent.width
            foreground: Commons.Color.popups.text
          }

          // Active window only
          Item {
            width: parent.width
            implicitHeight: Math.max(activeOnlyLabel.implicitHeight, activeOnlySwitch.implicitHeight)

            Text {
              id: activeOnlyLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Active window only"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            ToggleSwitch {
              id: activeOnlySwitch
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              checked: root.activeOnly
              trackHeight: Style.space(18)
              cursorPad: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              onToggled: { root.activeOnly = !root.activeOnly; root.saveConfig() }
            }
          }

          SliderRow {
            visible: !root.activeOnly
            bar: root.bar
            label: "Inactive opacity"
            valueText: Math.round(root.inactiveOpacity * 100) + "%"
            value: root.inactiveOpacity
            minimum: 0.0
            maximum: 1.0
            step: 0.05
            onValueEdited: function(v) { root.inactiveOpacity = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.inactiveOpacity = v; root.saveConfig() }
          }

          // Hide in fullscreen
          Item {
            width: parent.width
            implicitHeight: Math.max(fullscreenLabel.implicitHeight, fullscreenSwitch.implicitHeight)

            Text {
              id: fullscreenLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Hide in fullscreen"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            ToggleSwitch {
              id: fullscreenSwitch
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              checked: root.hideFullscreen
              trackHeight: Style.space(18)
              cursorPad: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              onToggled: { root.hideFullscreen = !root.hideFullscreen; root.saveConfig() }
            }
          }
        }

        // ---- Tab 1: Glow ----
        Column {
          visible: root.activeTab === 1
          width: parent.width
          spacing: Style.space(9)

          Item {
            width: parent.width
            implicitHeight: Math.max(bloomLabel.implicitHeight, bloomSwitch.implicitHeight)

            Text {
              id: bloomLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Outer bloom"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            ToggleSwitch {
              id: bloomSwitch
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              checked: root.glowEnabled
              trackHeight: Style.space(18)
              cursorPad: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              onToggled: { root.glowEnabled = !root.glowEnabled; root.saveConfig() }
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(9)
            enabled: root.glowEnabled
            opacity: root.glowEnabled ? 1.0 : 0.42

            SliderRow {
              bar: root.bar
              label: "Glow drop"
              valueText: Math.round(root.glowRadius) + " px"
              value: root.glowRadius
              minimum: 0.0
              maximum: 24.0
              step: 1.0
              integer: true
              onValueEdited: function(v) { root.glowRadius = v; root.pushLiveHyprland() }
              onValueCommitted: function(v) { root.glowRadius = v; root.saveConfig() }
            }

            SliderRow {
              bar: root.bar
              label: "Glow intensity"
              valueText: Math.round(root.glowIntensity * 100) + "%"
              value: root.glowIntensity
              minimum: 0.0
              maximum: 1.0
              step: 0.05
              onValueEdited: function(v) { root.glowIntensity = v; root.pushLiveHyprland() }
              onValueCommitted: function(v) { root.glowIntensity = v; root.saveConfig() }
            }

            SliderRow {
              bar: root.bar
              label: "Glow span"
              valueText: Math.round(root.glowLength * 100) + "%"
              value: root.glowLength
              minimum: 0.02
              maximum: 0.50
              step: 0.02
              onValueEdited: function(v) { root.glowLength = v; root.pushLiveHyprland() }
              onValueCommitted: function(v) { root.glowLength = v; root.saveConfig() }
            }

            // Bloom layers (1..6)
            Item {
              width: parent.width
              implicitHeight: Math.max(layersLabel.implicitHeight, layersRow.implicitHeight)

              Text {
                id: layersLabel
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: "Bloom layers"
                font.family: root.bar ? root.bar.fontFamily : Style.font.family
                font.pixelSize: Style.font.bodySmall
                color: Commons.Color.popups.text
                opacity: 0.88
              }

              Row {
                id: layersRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(4)

                Repeater {
                  model: [1, 2, 3, 4, 5, 6]
                  delegate: Button {
                    required property int modelData
                    text: String(modelData)
                    bordered: true
                    selected: root.glowLayers === modelData
                    fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                    fontSize: Style.font.bodySmall
                    horizontalPadding: Style.space(7)
                    verticalPadding: Style.space(3)
                    foreground: Commons.Color.popups.text
                    accent: Commons.Color.accent
                    onClicked: { root.glowLayers = modelData; root.saveConfig() }
                  }
                }
              }
            }
          }
        }

        // ---- Tab 2: Comet ----
        Column {
          visible: root.activeTab === 2
          width: parent.width
          spacing: Style.space(9)

          SliderRow {
            bar: root.bar
            label: "Brightness"
            valueText: Math.round(root.sparkOpacity * 100) + "%"
            value: root.sparkOpacity
            minimum: 0.0
            maximum: 1.0
            step: 0.05
            onValueEdited: function(v) {
              root.sparkOpacity = v
              if (v > 0.01) root.savedOpacity = v
              root.pushLiveHyprland()
            }
            onValueCommitted: function(v) {
              root.sparkOpacity = v
              if (v > 0.01) root.savedOpacity = v
              root.saveConfig()
            }
          }

          SliderRow {
            bar: root.bar
            label: "Tail length"
            valueText: Math.round(root.tailFraction * 100) + "%"
            value: root.tailFraction
            minimum: 0.02
            maximum: 0.85
            step: 0.02
            onValueEdited: function(v) { root.tailFraction = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.tailFraction = v; root.saveConfig() }
          }

          SliderRow {
            bar: root.bar
            label: "Tail drop-off"
            valueText: root.tailFalloff.toFixed(2)
            value: root.tailFalloff
            minimum: 0.50
            maximum: 5.00
            step: 0.05
            onValueEdited: function(v) { root.tailFalloff = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.tailFalloff = v; root.saveConfig() }
          }

          SliderRow {
            bar: root.bar
            label: "Head size"
            valueText: Math.round(root.headLength) + " px"
            value: root.headLength
            minimum: 2.0
            maximum: 40.0
            step: 1.0
            integer: true
            onValueEdited: function(v) { root.headLength = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.headLength = v; root.saveConfig() }
          }

          SliderRow {
            bar: root.bar
            label: "Smoothness"
            valueText: root.segments + " seg"
            value: root.segments
            minimum: 16
            maximum: 96
            step: 4
            integer: true
            onValueEdited: function(v) { root.segments = Math.round(v); root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.segments = Math.round(v); root.saveConfig() }
          }
        }
      }
    }
  }
}

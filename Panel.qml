import QtQuick
import QtQuick.Controls
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

Panel {
  id: root
  moduleName: "mati.animatrix"
  ipcTarget: "mati.animatrix"
  manageIpc: false

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Service {
    id: svc
    settings: root.settings
  }

  property string selectedCategory: "all"
  property string searchQuery: ""
  property bool showAdjust: false
  property bool showPower: false
  property bool showBuiltins: false
  property string draftMode: "auto"
  property real draftScale: 1.0
  property int draftAngleDeg: 0
  property real draftBright: 1.0
  property int selectedIndex: 0
  property bool cursorActive: false

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color accent: Commons.Color.accent
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color barIconColor: svc.activeDisplay && svc.available ? barForeground : Qt.darker(barForeground, 1.55)

  readonly property var categories: Model.buildCategories(svc.items)
  readonly property var filteredItems: Model.filterItems(svc.items, selectedCategory, searchQuery)

  readonly property string heroStatusText: {
    if (!svc.available) return strings.t("status.unavailable")
    if (!svc.activeDisplay) return strings.t("status.off")
    if (svc.builtinsEnabled) {
      var awake = Model.formatBuiltinName(svc.builtinAnimations && svc.builtinAnimations.awake ? svc.builtinAnimations.awake : "")
      return strings.t("status.builtin").arg(Model.sanitizePlainText(awake, 40))
    }
    if (svc.activeMode === "clear" || svc.activePath === "") return strings.t("status.cleared")
    var safeName = Model.sanitizePlainText(svc.activeName, 44)
    if (svc.activeKind === "gif") return strings.t("status.playing").arg(safeName)
    return strings.t("status.static").arg(safeName)
  }

  readonly property string toggleHint: svc.activeDisplay ? strings.t("action.turnOff") : strings.t("action.turnOn")

  function categoryLabel(cat) {
    var key = Model.categoryLabelKey(cat)
    if (key !== "") return strings.t(key)
    return Model.sanitizePlainText(cat, 20)
  }

  function syncDraftFromService() {
    draftMode = svc.activeMode === "pixel" || svc.activeMode === "scaled" ? svc.activeMode : "auto"
    draftScale = Math.max(0.2, Math.min(2.0, svc.mediaScale || 1.0))
    draftAngleDeg = Math.max(-180, Math.min(180, Model.radToDeg(svc.angle || 0.0)))
    draftBright = Math.max(0.1, Math.min(1.0, svc.mediaBright || 1.0))
  }

  function clampSelection() {
    if (filteredItems.length === 0) {
      selectedIndex = 0
      return
    }
    selectedIndex = Math.max(0, Math.min(filteredItems.length - 1, selectedIndex))
  }

  function moveGridCursor(dx, dy) {
    if (filteredItems.length === 0) return
    cursorActive = true
    var cols = 2
    var next = selectedIndex + dx + dy * cols
    selectedIndex = Math.max(0, Math.min(filteredItems.length - 1, next))
    if (panel.loadedContent && panel.loadedContent.gridView) {
      panel.loadedContent.gridView.positionViewAtIndex(selectedIndex, GridView.Contain)
    }
  }

  function activateSelectedItem() {
    if (filteredItems.length === 0) return
    clampSelection()
    var item = filteredItems[selectedIndex]
    if (item && item.path) {
      svc.applyMedia(item.path, "auto", draftScale, Model.degToRad(draftAngleDeg), draftBright)
    }
  }

  function applyDraftAdjustments() {
    if (!svc.activePath) return
    svc.applyMedia(svc.activePath, draftMode, draftScale, Model.degToRad(draftAngleDeg), draftBright)
  }

  function resetDraftAdjustments() {
    draftMode = "auto"
    draftScale = 1.0
    draftAngleDeg = 0
    draftBright = 1.0
    if (svc.activePath) applyDraftAdjustments()
  }

  function selectAwakeBuiltin(awakeName) {
    var b = svc.builtinAnimations || {}
    svc.setBuiltins(
      b.boot || "GlitchConstruction",
      awakeName,
      b.sleep || "BannerSwipe",
      b.shutdown || "GlitchOut"
    )
  }

  function scrollActiveCardIntoView() {
    if (!panel.loadedContent || !panel.loadedContent.gridView || !svc.activePath || svc.builtinsEnabled) return
    for (var i = 0; i < filteredItems.length; i++) {
      if (String(filteredItems[i].path || "") === svc.activePath) {
        selectedIndex = i
        panel.loadedContent.gridView.positionViewAtIndex(i, GridView.Contain)
        return
      }
    }
  }

  function pickCustomFile() {
    root.close()
    svc.pickAndImport()
  }

  onFilteredItemsChanged: clampSelection()

  onOpenedChanged: {
    if (opened) {
      cursorActive = false
      syncDraftFromService()
      svc.refreshAll()
      Qt.callLater(function() {
        if (panel.loadedContent) {
          panel.loadedContent.forceActiveFocus()
          root.scrollActiveCardIntoView()
        }
      })
    } else if (searchQuery !== "") {
      searchQuery = ""
    }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  ShellIpc {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function toggleDisplay(): string { svc.toggleDisplay(); return "ok" }
    function next(): string { svc.nextAnimation(""); return "ok" }
    function prev(): string { svc.prevAnimation(""); return "ok" }
    function clear(): string { svc.clearMatrix(); return "ok" }
    function set(path: string): string { svc.applyMedia(path, "auto"); return "ok" }
    function status(): string { return root.heroStatusText }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    tooltipText: root.heroStatusText
    iconComponent: Component {
      Item {
        AniMatrixIcon {
          anchors.centerIn: parent
          iconSize: button.iconSize
          color: root.barIconColor
          active: svc.activeDisplay && svc.available
          busy: svc.busy
        }
      }
    }
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) svc.toggleDisplay()
      else if (buttonCode === Qt.MiddleButton) svc.nextAnimation(root.selectedCategory)
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(640))

    content: PanelKeyCatcher {
      id: keyCatcher
      property alias gridView: galleryGrid
      property alias searchInput: searchField
      anchors.fill: parent
      implicitHeight: mainColumn.implicitHeight

      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) {
          root.cursorActive = true
          return
        }
        root.moveGridCursor(dx, dy)
      }
      onActivateRequested: if (root.cursorActive) root.activateSelectedItem()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "/") {
          searchField.forceActiveFocus()
        } else if (t === "n" || t === "N") {
          svc.nextAnimation(root.selectedCategory)
        } else if (t === "p" || t === "P") {
          svc.prevAnimation(root.selectedCategory)
        } else if (t === "t" || t === "T") {
          svc.toggleDisplay()
        }
      }

      Flickable {
        id: panelFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: mainColumn
          width: panelFlick.width
          spacing: Style.space(12)

        // ---------- Hero Header ----------
        PanelHero {
          id: hero
          width: parent.width
          title: strings.t("title")
          meta: root.heroStatusText
          foreground: root.foreground
          fontFamily: root.fontFamily
          iconOpacity: svc.activeDisplay && svc.available ? 1.0 : 0.45
          iconComponent: Component {
            AniMatrixIcon {
              iconSize: Style.font.display
              color: svc.activeDisplay && svc.available ? root.foreground : root.dim
              active: svc.activeDisplay && svc.available
              busy: svc.busy
            }
          }
          trailingControl: Component {
            ToggleSwitch {
              id: powerSwitch
              visible: svc.available
              checked: svc.activeDisplay
              busy: svc.busy
              foreground: hero.foreground
              onToggled: svc.toggleDisplay()

              PanelToolTip {
                visible: powerSwitch.containsMouse
                text: root.toggleHint
                fontFamily: hero.fontFamily
              }
            }
          }
        }

        // ---------- Error / Unavailable Banner ----------
        Text {
          textFormat: Text.PlainText
          visible: svc.lastError !== ""
          width: parent.width
          text: Model.sanitizePlainText(svc.lastError, 200)
          color: root.urgent
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        BorderSurface {
          visible: !svc.available
          width: parent.width
          implicitHeight: unavailableLabel.implicitHeight + Style.space(20)
          color: Style.normalFillFor(root.foreground, root.accent)
          borderSpec: Border.controlSpec("normal", root.foreground, root.accent)
          radius: Style.cornerRadius

          Text {
            id: unavailableLabel
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Style.space(10)
            text: strings.t("empty.unavailable")
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }
        }

        // ---------- Brightness ----------
        Column {
          visible: svc.available
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            text: strings.t("section.brightness")
            foreground: root.foreground
            fontFamily: root.fontFamily
          }

          Row {
            id: brightnessRow
            width: parent.width
            spacing: Style.space(6)
            readonly property real cellWidth: (width - spacing * 3) / 4

            Repeater {
              model: Model.BRIGHTNESS_LEVELS
              Button {
                required property var modelData
                width: brightnessRow.cellWidth
                text: strings.t(Model.brightnessLabelKey(String(modelData)))
                fontSize: Style.font.bodySmall
                foreground: root.foreground
                fontFamily: root.fontFamily
                bordered: true
                selected: svc.brightness === String(modelData)
                onClicked: svc.setBrightness(String(modelData))
              }
            }
          }
        }

        // ---------- Quick Actions ----------
        Flow {
          visible: svc.available
          width: parent.width
          spacing: Style.space(6)

          Button {
            text: strings.t("action.import")
            iconText: "+"
            fontSize: Style.font.bodySmall
            foreground: root.foreground
            fontFamily: root.fontFamily
            bordered: true
            onClicked: root.pickCustomFile()
          }

          Button {
            text: strings.t("action.builtin")
            fontSize: Style.font.bodySmall
            foreground: root.foreground
            fontFamily: root.fontFamily
            bordered: true
            selected: svc.builtinsEnabled || root.showBuiltins
            onClicked: {
              root.showBuiltins = !root.showBuiltins
              if (root.showBuiltins) {
                root.showAdjust = false
                root.showPower = false
              }
            }
          }

          Button {
            text: strings.t("action.adjust")
            fontSize: Style.font.bodySmall
            foreground: root.foreground
            fontFamily: root.fontFamily
            bordered: true
            selected: root.showAdjust
            onClicked: {
              root.syncDraftFromService()
              root.showAdjust = !root.showAdjust
              if (root.showAdjust) {
                root.showBuiltins = false
                root.showPower = false
              }
            }
          }

          Button {
            text: strings.t("action.options")
            fontSize: Style.font.bodySmall
            foreground: root.foreground
            fontFamily: root.fontFamily
            bordered: true
            selected: root.showPower
            onClicked: {
              root.showPower = !root.showPower
              if (root.showPower) {
                root.showBuiltins = false
                root.showAdjust = false
              }
            }
          }

          Button {
            text: strings.t("action.clear")
            fontSize: Style.font.bodySmall
            foreground: root.foreground
            fontFamily: root.fontFamily
            bordered: true
            active: !svc.builtinsEnabled && svc.activeMode === "clear"
            onClicked: svc.clearMatrix()
          }
        }

        // ---------- Collapsible Built-in Firmware Animations ----------
        BorderSurface {
          visible: svc.available && root.showBuiltins
          width: parent.width
          implicitHeight: builtinsCol.implicitHeight + Style.space(20)
          color: Style.normalFillFor(root.foreground, root.accent)
          borderSpec: Border.controlSpec("normal", root.foreground, root.accent)
          radius: Style.cornerRadius

          Column {
            id: builtinsCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(10)
            spacing: Style.space(8)

            PanelSectionHeader {
              text: strings.t("section.builtins")
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Row {
              id: awakeRow
              width: parent.width
              spacing: Style.space(6)
              readonly property var choices: svc.builtinChoices && svc.builtinChoices.awake ? svc.builtinChoices.awake : ["BinaryBannerScroll", "RogLogoGlitch"]
              readonly property real cellWidth: choices.length > 0 ? (width - spacing * (choices.length - 1)) / choices.length : width

              Repeater {
                model: awakeRow.choices
                Button {
                  required property var modelData
                  width: awakeRow.cellWidth
                  text: Model.formatBuiltinName(String(modelData))
                  fontSize: Style.font.bodySmall
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                  bordered: true
                  selected: svc.builtinsEnabled && svc.builtinAnimations && svc.builtinAnimations.awake === String(modelData)
                  onClicked: root.selectAwakeBuiltin(String(modelData))
                }
              }
            }
          }
        }

        // ---------- Collapsible Adjust Placement Section ----------
        BorderSurface {
          visible: svc.available && root.showAdjust
          width: parent.width
          implicitHeight: adjustCol.implicitHeight + Style.space(20)
          color: Style.normalFillFor(root.foreground, root.accent)
          borderSpec: Border.controlSpec("normal", root.foreground, root.accent)
          radius: Style.cornerRadius

          Column {
            id: adjustCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(10)
            spacing: Style.space(8)

            PanelSectionHeader {
              text: strings.t("section.adjust")
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Row {
              id: modeRow
              width: parent.width
              spacing: Style.space(6)
              readonly property var modes: ["auto", "pixel", "scaled"]
              readonly property real cellWidth: (width - spacing * 2) / 3

              Repeater {
                model: modeRow.modes
                Button {
                  required property var modelData
                  width: modeRow.cellWidth
                  text: strings.t("mode." + String(modelData))
                  fontSize: Style.font.bodySmall
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                  bordered: true
                  selected: root.draftMode === String(modelData)
                  onClicked: root.draftMode = String(modelData)
                }
              }
            }

            Column {
              width: parent.width
              spacing: Style.space(4)

              Row {
                width: parent.width
                Text {
                  textFormat: Text.PlainText
                  text: strings.t("adjust.scale")
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  width: parent.width / 2
                }
                Text {
                  textFormat: Text.PlainText
                  text: Commons.I18n.formatNumber(root.draftScale, 2) + "x"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  horizontalAlignment: Text.AlignRight
                  width: parent.width / 2
                }
              }

              PanelSlider {
                width: parent.width
                bar: root.bar
                minimum: 0.2
                maximum: 2.0
                step: 0.05
                value: root.draftScale
                onMoved: function(v) { root.draftScale = Math.round(v * 20) / 20 }
                onReleased: function(v) { root.draftScale = Math.round(v * 20) / 20 }
              }
            }

            Column {
              width: parent.width
              spacing: Style.space(4)

              Row {
                width: parent.width
                Text {
                  textFormat: Text.PlainText
                  text: strings.t("adjust.angle")
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  width: parent.width / 2
                }
                Text {
                  textFormat: Text.PlainText
                  text: Commons.I18n.formatNumber(root.draftAngleDeg) + "°"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  horizontalAlignment: Text.AlignRight
                  width: parent.width / 2
                }
              }

              PanelSlider {
                width: parent.width
                bar: root.bar
                minimum: -180
                maximum: 180
                step: 5
                integer: true
                value: root.draftAngleDeg
                onMoved: function(v) { root.draftAngleDeg = Math.round(v) }
                onReleased: function(v) { root.draftAngleDeg = Math.round(v) }
              }
            }

            Column {
              width: parent.width
              spacing: Style.space(4)

              Row {
                width: parent.width
                Text {
                  textFormat: Text.PlainText
                  text: strings.t("adjust.bright")
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  width: parent.width / 2
                }
                Text {
                  textFormat: Text.PlainText
                  text: Commons.I18n.formatNumber(Math.round(root.draftBright * 100)) + "%"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  horizontalAlignment: Text.AlignRight
                  width: parent.width / 2
                }
              }

              PanelSlider {
                width: parent.width
                bar: root.bar
                minimum: 0.1
                maximum: 1.0
                step: 0.05
                value: root.draftBright
                onMoved: function(v) { root.draftBright = Math.round(v * 20) / 20 }
                onReleased: function(v) { root.draftBright = Math.round(v * 20) / 20 }
              }
            }

            Row {
              width: parent.width
              spacing: Style.space(6)

              Button {
                width: (parent.width - parent.spacing) * 0.65
                text: strings.t("action.apply")
                fontSize: Style.font.bodySmall
                foreground: root.foreground
                fontFamily: root.fontFamily
                bordered: true
                selected: true
                onClicked: root.applyDraftAdjustments()
              }

              Button {
                width: (parent.width - parent.spacing) * 0.35
                text: strings.t("action.reset")
                fontSize: Style.font.bodySmall
                foreground: root.foreground
                fontFamily: root.fontFamily
                bordered: true
                onClicked: root.resetDraftAdjustments()
              }
            }
          }
        }

        // ---------- Collapsible Power Rules ----------
        Column {
          visible: svc.available && root.showPower
          width: parent.width
          spacing: Style.space(6)

          PanelSectionHeader {
            text: strings.t("section.power")
            foreground: root.foreground
            fontFamily: root.fontFamily
          }

          Toggle {
            width: parent.width
            implicitHeight: Style.space(42)
            label: strings.t("power.unplugged")
            titleSize: Style.font.bodySmall
            checked: svc.offWhenUnplugged
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: svc.setPowerFlag("unplugged", !svc.offWhenUnplugged)
          }

          Toggle {
            width: parent.width
            implicitHeight: Style.space(42)
            label: strings.t("power.lid")
            titleSize: Style.font.bodySmall
            checked: svc.offWhenLidClosed
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: svc.setPowerFlag("lid", !svc.offWhenLidClosed)
          }

          Toggle {
            width: parent.width
            implicitHeight: Style.space(42)
            label: strings.t("power.suspended")
            titleSize: Style.font.bodySmall
            checked: svc.offWhenSuspended
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: svc.setPowerFlag("suspended", !svc.offWhenSuspended)
          }
        }

        PanelSeparator {
          visible: svc.available
          foreground: root.foreground
        }

        // ---------- Animations & Backgrounds Header + Search ----------
        Column {
          visible: svc.available
          width: parent.width
          spacing: Style.space(8)

          Row {
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader {
              text: strings.t("section.backgrounds")
              foreground: root.foreground
              fontFamily: root.fontFamily
              anchors.verticalCenter: parent.verticalCenter
            }

            Item { width: Math.max(0, parent.width - parent.children[0].implicitWidth - countLabel.implicitWidth - parent.spacing * 2); height: 1 }

            Text {
              id: countLabel
              textFormat: Text.PlainText
              text: strings.tn("count.items", root.filteredItems.length).arg(Commons.I18n.formatNumber(root.filteredItems.length))
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          TextField {
            id: searchField
            width: parent.width
            foreground: root.foreground
            placeholderText: strings.t("search.placeholder")
            text: root.searchQuery
            onTextChanged: {
              root.searchQuery = text
              root.selectedIndex = 0
            }
            Keys.onEscapePressed: {
              if (text !== "") text = ""
              keyCatcher.forceActiveFocus()
            }
            Keys.onReturnPressed: root.activateSelectedItem()
            Keys.onEnterPressed: root.activateSelectedItem()
          }

          // ---------- Category Chips ----------
          Flow {
            id: categoryRow
            width: parent.width
            spacing: Style.space(5)

            Repeater {
              model: root.categories
              Button {
                required property var modelData
                text: root.categoryLabel(String(modelData))
                fontSize: Style.font.caption
                foreground: root.foreground
                fontFamily: root.fontFamily
                horizontalPadding: Style.space(8)
                verticalPadding: Style.space(3)
                bordered: true
                selected: root.selectedCategory === String(modelData)
                onClicked: {
                  root.selectedCategory = String(modelData)
                  root.selectedIndex = 0
                }
              }
            }
          }

          // ---------- Empty State ----------
          BorderSurface {
            visible: root.filteredItems.length === 0
            width: parent.width
            implicitHeight: emptyText.implicitHeight + Style.space(24)
            color: Style.normalFillFor(root.foreground, root.accent)
            borderSpec: Border.controlSpec("normal", root.foreground, root.accent)
            radius: Style.cornerRadius

            Text {
              id: emptyText
              textFormat: Text.PlainText
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(12)
              text: root.selectedCategory === "mine" && root.searchQuery === ""
                ? strings.t("empty.noUserFiles")
                : strings.t("empty.noMatches")
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.WordWrap
            }
          }

          // ---------- Preview Grid ----------
          GridView {
            id: galleryGrid
            visible: root.filteredItems.length > 0
            width: parent.width
            height: Math.min(Style.space(310), Math.ceil(root.filteredItems.length / 2) * cellHeight)
            cellWidth: Math.floor(width / 2)
            cellHeight: Style.space(104)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: cellHeight * 2
            model: root.filteredItems
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Item {
              id: tileRoot
              required property var modelData
              required property int index

              width: galleryGrid.cellWidth
              height: galleryGrid.cellHeight

              readonly property bool isActive: !svc.builtinsEnabled && svc.activePath === String(modelData.path || "")
              readonly property bool isHovered: tileMouse.containsMouse || (root.cursorActive && root.selectedIndex === index)
              readonly property bool isGif: String(modelData.kind || "") === "gif"

              BorderSurface {
                id: card
                anchors.fill: parent
                anchors.margins: Style.space(3)
                radius: Style.cornerRadius
                color: tileRoot.isActive
                  ? Style.selectedFillFor(root.foreground, root.accent)
                  : (tileRoot.isHovered ? Style.hoverFillFor(root.foreground, root.accent) : Style.normalFillFor(root.foreground, root.accent))
                borderSpec: Border.controlSpec(
                  tileRoot.isActive ? "selected" : (tileRoot.isHovered ? "hover-cursor" : "normal"),
                  root.foreground,
                  root.accent
                )

                Behavior on color { ColorAnimation { duration: Style.duration(120) } }

                // Dark matrix preview viewport
                Rectangle {
                  id: previewBox
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.top: parent.top
                  anchors.margins: Style.space(6)
                  height: Style.space(62)
                  radius: Math.max(2, Style.cornerRadius - 2)
                  color: "#090B0E"
                  clip: true

                  AnimatedImage {
                    visible: tileRoot.isGif
                    anchors.fill: parent
                    anchors.margins: Style.space(4)
                    source: tileRoot.isGif ? String(modelData.previewUrl || "") : ""
                    fillMode: Image.PreserveAspectFit
                    playing: root.opened && tileRoot.isGif
                    asynchronous: true
                    smooth: false
                    cache: false
                  }

                  Image {
                    visible: !tileRoot.isGif
                    anchors.fill: parent
                    anchors.margins: Style.space(4)
                    source: !tileRoot.isGif ? String(modelData.previewUrl || "") : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    sourceSize.width: 180
                    sourceSize.height: 90
                    smooth: true
                  }

                  // Kind badge
                  Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: Style.space(4)
                    radius: Math.max(2, Style.cornerRadius / 2)
                    color: Qt.rgba(0, 0, 0, 0.72)
                    implicitWidth: kindText.implicitWidth + Style.space(6)
                    implicitHeight: kindText.implicitHeight + Style.space(2)

                    Text {
                      id: kindText
                      textFormat: Text.PlainText
                      anchors.centerIn: parent
                      text: (tileRoot.isGif ? strings.t("badge.gif") : strings.t("badge.image"))
                        + (modelData.recommendedMode === "pixel" ? " · " + strings.t("badge.pixel") : "")
                      color: "#D8DEE9"
                      font.family: root.fontFamily
                      font.pixelSize: Math.max(8, Style.font.caption - 2)
                      font.bold: true
                    }
                  }

                  // Active indicator dot
                  Rectangle {
                    visible: tileRoot.isActive
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Style.space(5)
                    width: Style.space(7)
                    height: Style.space(7)
                    radius: width / 2
                    color: root.accent
                  }
                }

                // Title row
                Text {
                  textFormat: Text.PlainText
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(8)
                  anchors.bottomMargin: Style.space(6)
                  text: Model.sanitizePlainText(modelData.name, 40)
                  color: tileRoot.isActive ? Style.selectedStateColor(root.foreground, root.accent) : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: tileRoot.isActive
                  elide: Text.ElideRight
                }

                MouseArea {
                  id: tileMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  z: 1
                  onEntered: {
                    root.cursorActive = true
                    root.selectedIndex = tileRoot.index
                  }
                  onClicked: {
                    svc.applyMedia(
                      String(modelData.path || ""),
                      "auto",
                      root.draftScale,
                      Model.degToRad(root.draftAngleDeg),
                      root.draftBright
                    )
                  }
                }

                // Delete button for user library files (sits above tileMouse)
                Rectangle {
                  id: deleteBtn
                  visible: modelData.isUser === true && (tileMouse.containsMouse || deleteMouse.containsMouse)
                  anchors.right: previewBox.right
                  anchors.top: previewBox.top
                  anchors.margins: Style.space(4)
                  width: Style.space(20)
                  height: Style.space(20)
                  radius: width / 2
                  color: deleteMouse.containsMouse ? root.urgent : Qt.rgba(0, 0, 0, 0.78)
                  z: 3

                  Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "×"
                    color: "#FFFFFF"
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                  }

                  MouseArea {
                    id: deleteMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: svc.deleteUserAsset(String(modelData.path || ""))
                  }

                  PanelToolTip {
                    visible: deleteMouse.containsMouse
                    text: strings.t("action.delete")
                    fontFamily: root.fontFamily
                  }
                }
              }
            }
          }

          // ---------- Footer Controls ----------
          Row {
            width: parent.width
            spacing: Style.space(6)

            Button {
              text: strings.t("action.prev")
              iconText: "‹"
              fontSize: Style.font.caption
              foreground: root.foreground
              fontFamily: root.fontFamily
              bordered: true
              onClicked: svc.prevAnimation(root.selectedCategory)
            }

            Button {
              text: strings.t("action.next")
              iconText: "›"
              fontSize: Style.font.caption
              foreground: root.foreground
              fontFamily: root.fontFamily
              bordered: true
              onClicked: svc.nextAnimation(root.selectedCategory)
            }

            Item { width: Math.max(0, parent.width - parent.children[0].implicitWidth - parent.children[1].implicitWidth - openFolderBtn.implicitWidth - parent.spacing * 3); height: 1 }

            Button {
              id: openFolderBtn
              text: strings.t("action.openFolder")
              fontSize: Style.font.caption
              foreground: root.foreground
              fontFamily: root.fontFamily
              bordered: true
              onClicked: {
                svc.openUserFolder()
                root.close()
              }
            }
          }
        }
      }
      }
    }
  }
}

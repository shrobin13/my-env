import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

Panel {
  id: root
  moduleName: "user.notification-center"
  ipcTarget: "user.notification-center"
  manageIpc: true

  property var notifications: []
  property bool dndActive: false

  readonly property int unreadCount: {
    var count = 0
    var userState = notifPanel.userState
    var nowSec = Math.floor(Date.now() / 1000)
    for (var i = 0; i < notifications.length; i++) {
      var it = notifications[i]
      if (!Model.isCleared(userState, it) && !Model.isRead(userState, it.key) && !Model.isSnoozed(userState, it.key, nowSec) && !Model.isMuted(userState, it.app) &&
          !notifPanel.committedDeletes[it.key] && !notifPanel.pendingDeletesMap[it.key]) {
        count++
      }
    }
    return count
  }

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color dimColor: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.65)
  readonly property string manageScript: decodeURIComponent(Qt.resolvedUrl("manage.py").toString().replace(/^file:\/\//, ""))

  function updateNotifications() {
    try {
      root.notifications = Model.parseNotifications(liveFile.text(), historyFile.text())
    } catch (e) {
      root.notifications = []
    }
  }

  function updateQuiet() {
    try {
      var raw = quietFile.text()
      if (raw && raw.trim()) {
        var parsed = JSON.parse(raw)
        root.dndActive = !!parsed.dnd
      } else {
        root.dndActive = false
      }
    } catch (e) {
      root.dndActive = false
    }
  }

  function refresh() {
    liveFile.reload()
    historyFile.reload()
    quietFile.reload()
  }

  function toggleDnd() {
    Quickshell.execDetached(["python3", root.manageScript, "toggle-dnd"])
  }

  function open() {
    refresh()
    controller.show()
  }

  function close() {
    controller.hide()
  }

  function toggle() {
    opened ? close() : open()
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omarchy/notifications"

  Timer {
    id: notifDebounceTimer
    interval: root.opened ? 30 : 120
    repeat: false
    onTriggered: root.updateNotifications()
  }

  FileView {
    id: historyFile
    path: root.stateDir + "/history.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: notifDebounceTimer.restart()
  }

  FileView {
    id: liveFile
    path: root.stateDir + "/live.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: notifDebounceTimer.restart()
  }

  FileView {
    id: quietFile
    path: root.stateDir + "/quiet.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.updateQuiet()
  }

  // Periodic refresh while panel is open to reconcile snoozed expiry and time updates
  Timer {
    interval: 30000
    running: root.opened
    repeat: true
    onTriggered: root.updateNotifications()
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // ---- Status Bar Button ----
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.dndActive ? "\u{F009B}" : (root.unreadCount > 0 ? "\u{F116B}" : "\u{F009A}")
    active: root.opened
    tooltipText: root.dndActive
      ? strings.t("dnd")
      : (root.unreadCount > 0
         ? strings.tn("notifications", root.unreadCount).arg(root.unreadCount)
         : strings.t("noNotifications"))

    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton || buttonCode === Qt.MiddleButton) {
        root.toggleDnd()
      } else {
        root.toggle()
      }
    }
  }

  // ---- Full-screen Blur & Dim Backdrop (when Notification Center is open) ----
  Variants {
    model: root.opened ? Quickshell.screens : []

    delegate: Component {
      PanelWindow {
        required property var modelData
        screen: modelData
        visible: root.opened
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        anchors {
          top: true
          bottom: true
          left: true
          right: true
        }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "user-notification-center-backdrop"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle {
          anchors.fill: parent
          color: Qt.rgba(9 / 255, 10 / 255, 16 / 255, 0.55)
        }

        MouseArea {
          anchors.fill: parent
          onClicked: root.close()
        }
      }
    }
  }

  // ---- Popout Notification Center Panel ----
  KeyboardPanel {
    id: panel
    anchorItem: button
    focusTarget: keyCatcher
    owner: root
    bar: root.bar
    open: root.opened
    margin: Style.gapsOut
    contentWidth: panel.fittedContentWidth(
      Math.max(Style.space(280), Math.min(Style.space(500), panel.screenW - (2 * Style.gapsOut)))
    )
    contentHeight: panel.fittedContentHeight(Style.space(700), Style.space(800))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      clip: true
      blocked: notifPanel.isInputActive
      onCloseRequested: {
        if (notifPanel.searchQuery !== "") {
          notifPanel.clearSearch()
        } else {
          root.close()
        }
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onMoveRequested: function(dx, dy) { notifPanel.moveCursor(dx, dy) }
      onActivateRequested: notifPanel.activateSelected()
      onDeleteRequested: notifPanel.deleteSelected()
      onTextKey: function(text, modifiers) { notifPanel.handleTextKey(text, modifiers) }

      NotificationPanel {
        id: notifPanel
        anchors.fill: parent
        clip: true
        anchors.margins: Style.space(16)
        bar: root.bar
        panelOpened: root.opened
        dndActive: root.dndActive
        rawNotifications: root.notifications
        onCloseRequested: root.close()
      }
    }
  }
}

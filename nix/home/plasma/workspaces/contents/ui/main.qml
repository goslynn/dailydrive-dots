// Escritorios virtuales como puntos, sin nombres ni miniaturas:
//
//   activo    píldora alargada en color acento
//   ocupado   punto con el color del texto, medio opaco
//   vacío     punto casi apagado
//
// Clic cambia de escritorio; la rueda pasa al siguiente/anterior.
//
// A la derecha, el modo del escritorio activo como icon button tonal de M3
// (Material Symbols Rounded):
//
//   tiling    "dashboard" relleno sobre contenedor en acento
//   floating  "filter_none" en contorno, sin contenedor
//
// Clic en él alterna el modo (el mismo atajo de Krohnkite, Meta+Shift+T).
// El estado lo publica Krohnkite parcheado (nix/pkgs/krohnkite-desktop-mode.patch)
// como un U+200B al final del nombre del escritorio flotante.
//
// Los colores salen de Kirigami.Theme, o sea del esquema activo (matugen).
// El cambio va por D-Bus a KWin porque VirtualDesktopInfo.requestActivate
// no está expuesto a QML.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    readonly property int dot: Math.round(Kirigami.Units.gridUnit * 0.5)
    readonly property int activeWidth: dot * 3
    readonly property int gap: Math.round(dot * 0.8)

    readonly property string floatingMark: "\u200B"
    readonly property bool floating: {
        const i = desktopInfo.desktopIds.indexOf(desktopInfo.currentDesktop);
        const name = i >= 0 ? (desktopInfo.desktopNames[i] ?? "") : "";
        return name.endsWith(floatingMark);
    }

    // { idDeEscritorio: true } para los que tienen alguna ventana.
    property var occupied: ({})

    function recount() {
        const occ = {};
        for (let i = 0; i < taskRepeater.count; ++i) {
            const t = taskRepeater.itemAt(i);
            // Las ventanas "en todos los escritorios" encenderían todos.
            if (!t || !t.isWindow || t.onAll) {
                continue;
            }
            for (const d of t.desktops) {
                occ[d] = true;
            }
        }
        occupied = occ;
    }

    function kwin(member, args, signature) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/KWin",
            iface: "org.kde.KWin",
            member: member,
            arguments: args,
            signature: signature
        });
    }

    function toggleMode() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel",
            path: "/component/kwin",
            iface: "org.kde.kglobalaccel.Component",
            member: "invokeShortcut",
            arguments: ["KrohnkiteFloatingLayout"],
            signature: "(s)"
        });
    }

    TaskManager.VirtualDesktopInfo { id: desktopInfo }
    TaskManager.ActivityInfo { id: activityInfo }

    TaskManager.TasksModel {
        id: tasksModel
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: true
        activity: activityInfo.currentActivity
    }

    // Delegados invisibles: la forma sencilla de leer roles del modelo y
    // enterarse cuando una ventana cambia de escritorio.
    Repeater {
        id: taskRepeater
        model: tasksModel
        delegate: Item {
            required property var model
            readonly property var desktops: model.VirtualDesktops ?? []
            readonly property bool onAll: model.IsOnAllVirtualDesktops ?? false
            readonly property bool isWindow: model.IsWindow ?? false
            onDesktopsChanged: Qt.callLater(root.recount)
            onOnAllChanged: Qt.callLater(root.recount)
        }
        onItemAdded: Qt.callLater(root.recount)
        onItemRemoved: Qt.callLater(root.recount)
    }

    fullRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth + root.gap * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.fillHeight: true

        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            const delta = wheel.angleDelta.y || -wheel.angleDelta.x;
            if (delta < 0) {
                root.kwin("nextDesktop", [], "()");
            } else if (delta > 0) {
                root.kwin("previousDesktop", [], "()");
            }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: root.gap * 2

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.gap

                Repeater {
                    model: desktopInfo.desktopIds

                    delegate: MouseArea {
                        id: cell
                        required property var modelData
                        required property int index

                        readonly property bool active: modelData === desktopInfo.currentDesktop
                        readonly property bool busy: root.occupied[modelData] === true

                        width: pill.width
                        height: root.dot * 3
                        hoverEnabled: true
                        onClicked: root.kwin("setCurrentDesktop", [index + 1], "(i)")

                        Rectangle {
                            id: pill
                            anchors.verticalCenter: parent.verticalCenter
                            height: root.dot
                            radius: height / 2
                            width: cell.active ? root.activeWidth : root.dot
                            color: cell.active ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                            opacity: cell.active ? 1 : (cell.busy ? 0.6 : 0.22) + (cell.containsMouse ? 0.2 : 0)

                            Behavior on width {
                                NumberAnimation {
                                    duration: Kirigami.Units.longDuration
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on color {
                                ColorAnimation { duration: Kirigami.Units.longDuration }
                            }
                            Behavior on opacity {
                                NumberAnimation { duration: Kirigami.Units.longDuration }
                            }
                        }
                    }
                }
            }

            // Icon button tonal (M3): 24 de icono en un contenedor de forma
            // completa. Las proporciones salen de `dot` para escalar con la
            // fuente como los puntos.
            MouseArea {
                id: mode
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(root.dot * 4.4)
                height: Math.round(root.dot * 3.2)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleMode()

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: root.floating
                        ? "transparent"
                        : Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                    border.width: root.floating ? 1 : 0
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.3)

                    Behavior on color {
                        ColorAnimation { duration: Kirigami.Units.longDuration }
                    }
                }

                // State layer: 8 % del color del contenido al pasar por encima.
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: glyph.color
                    opacity: mode.pressed ? 0.12 : (mode.containsMouse ? 0.08 : 0)

                    Behavior on opacity {
                        NumberAnimation { duration: Kirigami.Units.shortDuration }
                    }
                }

                Text {
                    id: glyph
                    anchors.centerIn: parent
                    text: root.floating ? "filter_none" : "dashboard"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: Math.round(root.dot * 2.1)
                    font.variableAxes: {
                        "FILL": root.floating ? 0 : 1,
                        "wght": 500,
                        "opsz": 20
                    }
                    color: root.floating
                        ? Kirigami.Theme.textColor
                        : Kirigami.Theme.highlightColor
                    renderType: Text.QtRendering

                    Behavior on color {
                        ColorAnimation { duration: Kirigami.Units.longDuration }
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#11131d"
    focus: true
    readonly property int passwordLength: @PASSWORD_LENGTH@
    property bool revealed: false
    property bool authenticating: false
    property string errorText: ""
    property date now: new Date()
    property int sessionIndex: sessionModel.lastIndex
    readonly property string account: "@USER@"

    function reveal() {
        revealed = true
        errorText = ""
        password.forceActiveFocus()
    }
    function cover() {
        if (authenticating) return
        password.clear()
        errorText = ""
        revealed = false
        root.forceActiveFocus()
    }
    function submit() {
        if (!revealed || authenticating || password.text.length === 0) return
        autoSubmit.stop()
        authenticating = true
        sddm.login(account, password.text, sessionIndex)
    }
    Keys.onPressed: event => {
        if (!revealed) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) reveal()
            event.accepted = true
        } else if (event.key === Qt.Key_Escape) {
            cover()
            event.accepted = true
        }
    }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    Timer { id: autoSubmit; interval: 200; onTriggered: root.submit() }
    Connections {
        target: sddm
        function onLoginFailed() {
            root.authenticating = false
            password.clear()
            root.errorText = "Password not accepted. Try again."
            password.forceActiveFocus()
        }
    }

    Image {
        anchors.fill: parent
        source: "Assets/wallpaper.png"
        fillMode: Image.PreserveAspectCrop
    }
    Image {
        anchors.fill: parent
        source: "Assets/blurred.png"
        fillMode: Image.PreserveAspectCrop
        opacity: root.revealed ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: root.revealed ? "#520e101a" : "#1f0e101a" }
            GradientStop { position: 1; color: root.revealed ? "#7a0e101a" : "#610e101a" }
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: !root.revealed
        onClicked: root.forceActiveFocus()
    }
    Item {
        anchors.fill: parent
        anchors.bottomMargin: 86
        Column {
            anchors.centerIn: parent
            spacing: 8
            opacity: root.revealed ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(root.now, "HH:mm")
                color: "#f2f0fa"
                font.family: "Adwaita Sans"
                font.pixelSize: 112
                font.weight: Font.ExtraLight
                font.letterSpacing: -4
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(root.now, "dddd, dd MMMM")
                color: "#d1d0d9"
                font.family: "Adwaita Sans"
                font.pixelSize: 14
                font.letterSpacing: 2
            }
        }
        Column {
            id: profile
            anchors.centerIn: parent
            spacing: 18
            opacity: root.revealed ? 1 : 0
            visible: opacity > 0
            enabled: root.revealed && !root.authenticating
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 98; height: 98
                radius: 49
                color: "transparent"
                border.color: "#1ff2f0fa"
                border.width: 1
                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    source: "Assets/default-avatar.svg"
                    fillMode: Image.PreserveAspectFit
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.account
                color: "#f2f0fa"
                font.family: "Adwaita Sans"
                font.pixelSize: 23
                font.weight: Font.Medium
            }
            TextInput {
                id: password
                anchors.horizontalCenter: parent.horizontalCenter
                width: 320; height: 50
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                color: "#f2f0fa"
                font.family: "Adwaita Sans"
                font.pixelSize: 14
                font.letterSpacing: 5
                echoMode: TextInput.Password
                passwordCharacter: "•"
                passwordMaskDelay: 0
                cursorVisible: false
                cursorDelegate: Item {}
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhHiddenText
                selectByMouse: false
                onAccepted: root.submit()
                onTextChanged: {
                    autoSubmit.stop()
                    root.errorText = ""
                    if (root.revealed && !root.authenticating && root.passwordLength > 0 && text.length === root.passwordLength) autoSubmit.start()
                }
                Keys.onEscapePressed: root.cover()
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                height: 20
                text: root.authenticating ? "Signing in…" : root.errorText || (keyboard.capsLock ? "Caps Lock is on" : "")
                color: "#f9e2af"
                font.family: "Adwaita Sans"
                font.pixelSize: 13
            }
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40
        width: footer.implicitWidth + 44
        height: 44
        radius: 22
        color: "#7512141e"
        border.color: "#29f2f0fa"
        Row {
            id: footer
            anchors.centerIn: parent
            spacing: 22
            Text { text: "EN"; color: "#d1d0d9"; font.family: "Adwaita Sans"; font.pixelSize: 12; font.weight: Font.DemiBold; font.letterSpacing: 1 }
            Text { text: root.revealed ? "Esc to return" : "Press Space or Enter to continue"; color: "#d1d0d9"; font.family: "Adwaita Sans"; font.pixelSize: 12 }
            Text {
                text: "Hyprland";
                MouseArea { anchors.fill: parent; enabled: root.revealed; onClicked: sessions.open() }
                color: "#d1d0d9"; font.family: "Adwaita Sans"; font.pixelSize: 12 }
        }
    }
    Menu {
        id: sessions
        x: root.width / 2 - width / 2
        y: root.height - height - 98
        Instantiator {
            model: sessionModel
            delegate: MenuItem {
                required property int index
                required property string name
                text: name
                onTriggered: root.sessionIndex = index
            }
            onObjectAdded: (index, object) => sessions.insertItem(index, object)
            onObjectRemoved: (index, object) => sessions.removeItem(object)
        }
    }
}

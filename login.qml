import QtCore
import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import com.tcpclient

Window {
    id: root
    width: regularFontSizeSetting.value * 24
    height: regularFontSizeSetting.value * 32
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

    TcpClient {
        id: client

        onConnected: {
            srcTestValue.text = "连接成功";
        }

        onDisconnected: {
        }

        onMessageReceived: (message)=> {
        }

        onErrorOccurred: (error)=> {
            srcTestValue.text = "连接异常";
        }
    }

    DropShadow {
        anchors.fill: rootBack
        radius: regularFontSizeSetting.value / 4 * 3
        samples: regularFontSizeSetting.value
        color: shadowColorSettingInput.text
        source: rootBack
    }

    Rectangle {
        id: rootBack
        anchors {
            fill: parent
            margins: regularFontSizeSetting.value / 2
        }
        radius: windowRadiusSetting.value / 2
        color: darkColorSettingInput.text
        MouseArea {
            anchors.fill: parent
            onPressed: (mouse) => {
                if (mouse.button === Qt.LeftButton) root.startSystemMove()
            }
        }
        Rectangle {
            id: setting
            anchors {
                top: parent.top
                left: parent.left
            }
            width: windowRadiusSetting.value > regularFontSizeSetting.value * 3 ? windowRadiusSetting.value : regularFontSizeSetting.value * 3
            height: width
            radius: elementRadiusSetting.value
            topLeftRadius: windowRadiusSetting.value
            color: darkColorSettingInput.text
            ColorAnimation {
                id: settingParallelAnimation
                target: setting
                property: "color"
                to: brightColorSettingInput.text
                duration: animationTimeSetting.value
            }
            ColorAnimation {
                id: settingParallelAnimationReverse
                target: setting
                property: "color"
                to: darkColorSettingInput.text
                duration: animationTimeSetting.value
            }
            Text {
                id: settingLabel
                anchors {
                    top: parent.top
                    right: parent.right
                    bottom: parent.bottom
                }
                width: parent.width + this.font.pixelSize / 4
                text: loginArea.visible ? qsTr("") : qsTr("󰮲")
                color: textColorSettingInput.text
                font.bold: true
                font.family: themeConfig.value("nerdFont")
                font.pixelSize: {
                    return Math.floor(windowRadiusSetting.value / 3 > regularFontSizeSetting.value * 2 ? windowRadiusSetting.value / 3 : regularFontSizeSetting.value * 2);
                }
                ColorAnimation {
                    id: settingLabelParallelAnimation
                    target: settingLabel
                    property: "color"
                    to: lightColorSettingInput.text
                    duration: animationTimeSetting.value
                }
                ColorAnimation {
                    id: settingLabelParallelAnimationReverse
                    target: settingLabel
                    property: "color"
                    to: textColorSettingInput.text
                    duration: animationTimeSetting.value
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: settingMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    settingParallelAnimationReverse.stop();
                    settingLabelParallelAnimationReverse.stop();
                    settingParallelAnimation.start();
                    settingLabelParallelAnimation.start();
                }
                onExited: {
                    settingParallelAnimation.stop();
                    settingLabelParallelAnimation.stop();
                    settingParallelAnimationReverse.start();
                    settingLabelParallelAnimationReverse.start();
                }
                onClicked: {
                    loginArea.visible = (!loginArea.visible);
                    settingArea.visible = (!loginArea.visible);
                }
            }
        }

        Rectangle {
            id: exit
            anchors {
                top: parent.top
                right: parent.right
            }
            width: windowRadiusSetting.value > regularFontSizeSetting.value * 3 ? windowRadiusSetting.value : regularFontSizeSetting.value * 3
            height: width
            radius: elementRadiusSetting.value
            topRightRadius: windowRadiusSetting.value
            color: darkColorSettingInput.text
            ColorAnimation {
                id: exitParallelAnimation
                target: exit
                property: "color"
                to: brightColorSettingInput.text
                duration: animationTimeSetting.value
            }
            ColorAnimation {
                id: exitParallelAnimationReverse
                target: exit
                property: "color"
                to: darkColorSettingInput.text
                duration: animationTimeSetting.value
            }
            Text {
                id: exitLabel
                anchors {
                    top: parent.top
                    right: parent.right
                    bottom: parent.bottom
                }
                width: {
                    return parent.width;
                }
                text: qsTr("")
                color: textColorSettingInput.text
                font.bold: true
                font.pixelSize: {
                    return Math.floor(windowRadiusSetting.value / 2 > regularFontSizeSetting.value * 2 ? windowRadiusSetting.value / 2 : regularFontSizeSetting.value * 2);
                }
                ColorAnimation {
                    id: exitLabelParallelAnimation
                    target: exitLabel
                    property: "color"
                    to: lightColorSettingInput.text
                    duration: animationTimeSetting.value
                }
                ColorAnimation {
                    id: exitLabelParallelAnimationReverse
                    target: exitLabel
                    property: "color"
                    to: textColorSettingInput.text
                    duration: animationTimeSetting.value
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: exitMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    exitParallelAnimationReverse.stop();
                    exitLabelParallelAnimationReverse.stop();
                    exitParallelAnimation.start();
                    exitLabelParallelAnimation.start();
                }
                onExited: {
                    exitParallelAnimation.stop();
                    exitLabelParallelAnimation.stop();
                    exitParallelAnimationReverse.start();
                    exitLabelParallelAnimationReverse.start();
                }
                onClicked: {
                    Qt.quit();
                }
            }
        }
    }

    Rectangle {
        id: loginArea
        anchors {
            left: rootBack.left
            right: rootBack.right
        }
        y: rootBack.height / 3
        height: parent.height - y - rootBack.anchors.margins
        bottomLeftRadius: windowRadiusSetting.value
        bottomRightRadius: windowRadiusSetting.value
        color: darkColorSettingInput.text
        Rectangle {
            id: srcBorder
            x: regularFontSizeSetting.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.value * 2
            radius: elementRadiusSetting.value
            color: srcInput.activeFocus ? brightColorSettingInput.text : darkColorSettingInput.text
            Rectangle {
                id: srcArea
                anchors{
                    fill: parent
                    margins: 1
                }
                radius: elementRadiusSetting.value
                color: mediumColorSettingInput.text
                TextInput {
                    id: srcInput
                    anchors.fill: parent
                    leftPadding: regularFontSizeSetting.value / 2
                    rightPadding: regularFontSizeSetting.value / 2
                    clip: true
                    color: lightColorSettingInput.text
                    font.pixelSize: regularFontSizeSetting.value
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: srcInputPlaceholder
                        anchors.fill: parent
                        leftPadding: regularFontSizeSetting.value / 2
                        rightPadding: regularFontSizeSetting.value / 2
                        text: qsTr("于此键入服务地址")
                        color: textColorSettingInput.text
                        font.pixelSize: regularFontSizeSetting.value
                        verticalAlignment: Text.AlignVCenter
                        visible: srcInput.length === 0 && !srcInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: srcTestArea
            x: regularFontSizeSetting.value * 2
            y: srcBorder.y + srcBorder.height + regularFontSizeSetting.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.value / 2 * 3
            color: darkColorSettingInput.text
            Rectangle {
                id: srcTestButton
                anchors {
                    top: parent.top
                    left: parent.left
                    bottom: parent.bottom
                }
                width: {
                    return regularFontSizeSetting.value * 5;
                }
                radius: {
                    return elementRadiusSetting.value;
                }
                color: brightColorSettingInput.text
                opacity: .7
                NumberAnimation {
                    id: srcTestButtonParallelAnimation
                    target: srcTestButton
                    property: "opacity"
                    to: 1
                    duration: animationTimeSetting.value
                }
                NumberAnimation {
                    id: srcTestButtonParallelAnimationReverse
                    target: srcTestButton
                    property: "opacity"
                    to: .7
                    duration: animationTimeSetting.value
                }
                Text {
                    id: srcTestButtonLabel
                    anchors.centerIn: parent
                    text: qsTr("测试连接")
                    color: lightColorSettingInput.text
                    font.bold: true
                    font.pixelSize: {
                        return Math.floor(regularFontSizeSetting.value / 4 * 3);
                    }
                }
                MouseArea {
                    id: srcTestButtonMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                        srcTestButtonParallelAnimationReverse.stop();
                        srcTestButtonParallelAnimation.start();
                    }
                    onExited: {
                        srcTestButtonParallelAnimation.stop();
                        srcTestButtonParallelAnimationReverse.start();
                    }
                    onClicked: {
                        if (srcInput.length === 0) srcInput.focus = true;
                        else {
                            client.disconnectFromHost();
                            srcTestValue.text = "测试中";
                            let srcHost = srcInput.text.substring(0, srcInput.text.indexOf(":"));
                            let srcPort = srcInput.text.substring(srcInput.text.indexOf(":") + 1, srcInput.text.length);
                            client.connectToHost(srcHost, srcPort);
                        }
                    }
                }
            }
            Text {
                id: srcTestValue
                anchors {
                    top: parent.top
                    right: parent.right
                    bottom: parent.bottom
                }
                text: qsTr("尚未测试")
                color: lightColorSettingInput.text
                font.pixelSize: {
                    return Math.floor(regularFontSizeSetting.value / 4 * 3);
                }
                verticalAlignment: Text.AlignVCenter
            }
        }
        Rectangle {
            id: loginUserBorder
            x: regularFontSizeSetting.value * 2
            y: srcTestArea.y + srcTestArea.height + regularFontSizeSetting.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.value * 2
            radius: elementRadiusSetting.value
            color: loginUserInput.activeFocus ? brightColorSettingInput.text : darkColorSettingInput.text
            Rectangle {
                id: loginUser
                anchors{
                    fill: parent
                    margins: 1
                }
                radius: elementRadiusSetting.value
                color: mediumColorSettingInput.text
                TextInput {
                    id: loginUserInput
                    anchors.fill: parent
                    leftPadding: regularFontSizeSetting.value / 2
                    rightPadding: regularFontSizeSetting.value / 2
                    clip: true
                    color: lightColorSettingInput.text
                    font.pixelSize: regularFontSizeSetting.value
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginUserInputPlaceholder
                        anchors.fill: parent
                        leftPadding: regularFontSizeSetting.value / 2
                        rightPadding: regularFontSizeSetting.value / 2
                        text: qsTr("于此键入账户")
                        color: textColorSettingInput.text
                        font.pixelSize: regularFontSizeSetting.value
                        verticalAlignment: Text.AlignVCenter
                        visible: loginUserInput.length === 0 && !loginUserInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: loginPasswordBorder
            x: regularFontSizeSetting.value * 2
            y: loginUserBorder.y + loginUserBorder.height + regularFontSizeSetting.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.value * 2
            radius: elementRadiusSetting.value
            color: loginPasswordInput.activeFocus ? brightColorSettingInput.text : darkColorSettingInput.text
            Rectangle {
                id: loginPassword
                anchors {
                    fill: parent
                    margins: 1
                }
                radius: elementRadiusSetting.value
                color: mediumColorSettingInput.text
                TextInput {
                    id: loginPasswordInput
                    anchors.fill: parent
                    leftPadding: regularFontSizeSetting.value / 2
                    rightPadding: regularFontSizeSetting.value / 2
                    clip: true
                    echoMode: TextInput.Password
                    color: lightColorSettingInput.text
                    font.pixelSize: regularFontSizeSetting.value
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginPasswordInputPlaceholder
                        anchors.fill: parent
                        leftPadding: regularFontSizeSetting.value / 2
                        rightPadding: regularFontSizeSetting.value / 2
                        text: qsTr("于此键入密码")
                        color: textColorSettingInput.text
                        font.pixelSize: regularFontSizeSetting.value
                        verticalAlignment: Text.AlignVCenter
                        visible: loginPasswordInput.length === 0 && !loginPasswordInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: loginButton
            x: regularFontSizeSetting.value * 2
            y: loginPasswordBorder.y + loginPasswordBorder.height + regularFontSizeSetting.value * 1
            width: parent.width - x * 2
            height: regularFontSizeSetting.value / 2 * 5
            radius: elementRadiusSetting.value
            color: brightColorSettingInput.text
            opacity: .7
            NumberAnimation {
                id: loginButtonParallelAnimation
                target: loginButton
                property: "opacity"
                to: 1
                duration: animationTimeSetting.value
            }
            NumberAnimation {
                id: loginButtonParallelAnimationReverse
                target: loginButton
                property: "opacity"
                to: .7
                duration: animationTimeSetting.value
            }
            Text {
                id: loginButtonLabel
                anchors.centerIn: parent
                text: qsTr("登录")
                color: lightColorSettingInput.text
                font.bold: true
                font.pixelSize: {
                    return Math.floor(regularFontSizeSetting.value / 4 * 5);
                }
            }
            MouseArea {
                id: loginButtonMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    loginButtonParallelAnimationReverse.stop();
                    loginButtonParallelAnimation.start();
                }
                onExited: {
                    loginButtonParallelAnimation.stop();
                    loginButtonParallelAnimationReverse.start();
                }
                onClicked: {
                    if (srcInput.length === 0) srcInput.focus = true;
                    else if (loginUserInput.length === 0) loginUserInput.focus = true;
                    else if (loginPasswordInput.length === 0) loginPasswordInput.focus = true;
                    else {
                    }
                }
            }
        }
        Text {
            id: leftLink
            x: regularFontSizeSetting.value * 2
            y: loginButton.y + loginButton.height + regularFontSizeSetting.value * 2
            width: parent.width / 2 - x
            height: regularFontSizeSetting.value
            text: qsTr("扫码登录")
            color: brightColorSettingInput.text
            font.pixelSize: regularFontSizeSetting.value
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: .7
            NumberAnimation {
                id: leftLinkParallelAnimation
                target: leftLink
                property: "opacity"
                to: 1
                duration: animationTimeSetting.value
            }
            NumberAnimation {
                id: leftLinkParallelAnimationReverse
                target: leftLink
                property: "opacity"
                to: .7
                duration: animationTimeSetting.value
            }
            MouseArea {
                id: leftLinkMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    leftLinkParallelAnimationReverse.stop();
                    leftLinkParallelAnimation.start();
                }
                onExited: {
                    leftLinkParallelAnimation.stop();
                    leftLinkParallelAnimationReverse.start();
                }
                onClicked: {
                }
            }
        }
        Text {
            id: rightLink
            x: parent.width / 2
            y: loginButton.y + loginButton.height + regularFontSizeSetting.value * 2
            width: x - leftLink.x
            height: regularFontSizeSetting.value
            text: qsTr("注册账户")
            color: brightColorSettingInput.text
            font.pixelSize: regularFontSizeSetting.value
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: .7
            NumberAnimation {
                id: rightLinkParallelAnimation
                target: rightLink
                property: "opacity"
                to: 1
                duration: animationTimeSetting.value
            }
            NumberAnimation {
                id: rightLinkParallelAnimationReverse
                target: rightLink
                property: "opacity"
                to: .7
                duration: animationTimeSetting.value
            }
            MouseArea {
                id: rightLinkMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    rightLinkParallelAnimationReverse.stop();
                    rightLinkParallelAnimation.start();
                }
                onExited: {
                    rightLinkParallelAnimation.stop();
                    rightLinkParallelAnimationReverse.start();
                }
                onClicked: {
                }
            }
        }
    }

    Rectangle {
        id: settingArea
        visible: false
        anchors {
            left: rootBack.left
            right: rootBack.right
        }
        y: setting.height * 3 / 2
        height: parent.height - y - rootBack.anchors.margins
        bottomLeftRadius: windowRadiusSetting.value
        bottomRightRadius: windowRadiusSetting.value
        color: darkColorSettingInput.text
        Rectangle {
            id: windowRadiusSettingArea
            x: regularFontSizeSetting.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.value * 2
            radius: elementRadiusSetting.value
            color: srcInput.activeFocus ? brightColorSettingInput.text : darkColorSettingInput.text
            Slider {
                id: windowRadiusSetting
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                height: parent.height / 2
                to: 64
                value: themeConfig.value("windowRadius")
                stepSize: 1
                background: null
                Rectangle {
                    y: parent.height / 3
                    width: parent.width
                    height: parent.height / 3
                    radius: elementRadiusSetting.value / (regularFontSizeSetting.value / 2)
                    color: mediumColorSettingInput.text
                }
                handle: null
                Rectangle {
                    x: (parent.width - width) / parent.to * parent.value
                    width: regularFontSizeSetting.value
                    height: regularFontSizeSetting.value
                    radius: elementRadiusSetting.value / 2
                    color: textColorSettingInput.text
                }
            }
            Text {
                id: windowRadiusSettingLabel
                anchors {
                    top: windowRadiusSetting.bottom
                    left: parent.left
                    bottom: parent.bottom
                }
                height: parent.height / 2
                text: qsTr("窗口圆角尺寸")
                color: textColorSettingInput.text
                font.pixelSize: regularFontSizeSetting.value
            }
            Text {
                id: windowRadiusSettingValue
                anchors {
                    top: windowRadiusSetting.bottom
                    right: parent.right
                    bottom: parent.bottom
                }
                height: parent.height / 2
                text: windowRadiusSetting.value
                color: textColorSettingInput.text
                font.pixelSize: regularFontSizeSetting.value
            }
        }
        Rectangle {
            id: elementRadiusSettingArea
            x: regularFontSizeSetting.value * 2
            y: windowRadiusSettingArea.y + windowRadiusSettingArea.height + regularFontSizeSetting.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.value * 2
            radius: elementRadiusSetting.value
            color: srcInput.activeFocus ? brightColorSettingInput.text : darkColorSettingInput.text
            Slider {
                id: elementRadiusSetting
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                height: parent.height / 2
                to: windowRadiusSetting.value / 2
                value: themeConfig.value("elementRedius")
                stepSize: 1
                background: null
                Rectangle {
                    y: parent.height / 3
                    width: parent.width
                    height: parent.height / 3
                    radius: elementRadiusSetting.value / (regularFontSizeSetting.value / 2)
                    color: mediumColorSettingInput.text
                }
                handle: null
                Rectangle {
                    x: (parent.width - width) / parent.to * parent.value
                    width: regularFontSizeSetting.value
                    height: regularFontSizeSetting.value
                    radius: elementRadiusSetting.value / 2
                    color: textColorSettingInput.text
                }
            }
            Text {
                id: elementRadiusSettingLabel
                anchors {
                    top: elementRadiusSetting.bottom
                    left: parent.left
                    bottom: parent.bottom
                }
                height: parent.height / 2
                text: qsTr("元素圆角尺寸")
                color: textColorSettingInput.text
                font.pixelSize: regularFontSizeSetting.value
            }
            Text {
                id: elementRadiusSettingValue
                anchors {
                    top: elementRadiusSetting.bottom
                    right: parent.right
                    bottom: parent.bottom
                }
                height: parent.height / 2
                text: elementRadiusSetting.value
                color: textColorSettingInput.text
                font.pixelSize: regularFontSizeSetting.value
            }
        }
        Rectangle {
            id: regularFontSizeSettingArea
            x: regularFontSizeSetting.value * 2
            y: elementRadiusSettingArea.y + elementRadiusSettingArea.height + regularFontSizeSetting.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.value * 2
            radius: elementRadiusSetting.value
            color: srcInput.activeFocus ? brightColorSettingInput.text : darkColorSettingInput.text
            Slider {
                id: regularFontSizeSetting
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                height: parent.height / 2
                from: 8
                to: 24
                value: themeConfig.value("regularFontSize")
                stepSize: 1
                background: null
                Rectangle {
                    y: parent.height / 3
                    width: parent.width
                    height: parent.height / 3
                    radius: elementRadiusSetting.value / (regularFontSizeSetting.value / 2)
                    color: mediumColorSettingInput.text
                }
                handle: null
                Rectangle {
                    x: (parent.width - width) / parent.to * parent.value
                    width: regularFontSizeSetting.value
                    height: regularFontSizeSetting.value
                    radius: elementRadiusSetting.value / 2
                    color: textColorSettingInput.text
                }
            }
            Text {
                id: regularFontSizeSettingLabel
                anchors {
                    top: regularFontSizeSetting.bottom
                    left: parent.left
                    bottom: parent.bottom
                }
                height: parent.height / 2
                text: qsTr("基准字体大小")
                color: textColorSettingInput.text
                font.pixelSize: regularFontSizeSetting.value
            }
            Text {
                id: regularFontSizeSettingValue
                anchors {
                    top: regularFontSizeSetting.bottom
                    right: parent.right
                    bottom: parent.bottom
                }
                height: parent.height / 2
                text: regularFontSizeSetting.value
                color: textColorSettingInput.text
                font.pixelSize: regularFontSizeSetting.value
            }
        }
        Rectangle {
            id: animationTimeSettingArea
            x: regularFontSizeSetting.value * 2
            y: regularFontSizeSettingArea.y + regularFontSizeSettingArea.height + regularFontSizeSetting.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.value * 2
            radius: elementRadiusSetting.value
            color: srcInput.activeFocus ? brightColorSettingInput.text : darkColorSettingInput.text
            Slider {
                id: animationTimeSetting
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                height: parent.height / 2
                from: 0
                to: 3000
                value: themeConfig.value("animationTime")
                stepSize: 50
                background: null
                Rectangle {
                    y: parent.height / 3
                    width: parent.width
                    height: parent.height / 3
                    radius: elementRadiusSetting.value / (regularFontSizeSetting.value / 2)
                    color: mediumColorSettingInput.text
                }
                handle: null
                Rectangle {
                    x: (parent.width - width) / parent.to * parent.value
                    width: regularFontSizeSetting.value
                    height: regularFontSizeSetting.value
                    radius: elementRadiusSetting.value / 2
                    color: textColorSettingInput.text
                }
            }
            Text {
                id: animationTimeSettingLabel
                anchors {
                    top: animationTimeSetting.bottom
                    left: parent.left
                    bottom: parent.bottom
                }
                height: parent.height / 2
                text: qsTr("动画过渡时间")
                color: textColorSettingInput.text
                font.pixelSize: regularFontSizeSetting.value
            }
            Text {
                id: animationTimeSettingValue
                anchors {
                    top: animationTimeSetting.bottom
                    right: parent.right
                    bottom: parent.bottom
                }
                height: parent.height / 2
                text: animationTimeSetting.value
                color: textColorSettingInput.text
                font.pixelSize: regularFontSizeSetting.value
            }
        }
        Rectangle {
            id: colorSettingArea
            x: regularFontSizeSetting.value * 2
            y: animationTimeSettingArea.y + animationTimeSettingArea.height + regularFontSizeSetting.value;
            width: parent.width - x * 2
            height: regularFontSizeSetting.value * 8
            color: darkColorSettingInput.text
            Rectangle {
                id: darkColorSettingArea
                anchors {
                    top: parent.top
                    left: parent.left
                }
                width: parent.width / 2
                height: regularFontSizeSetting.value * 2
                color: darkColorSettingInput.text
                Text {
                    id: darkColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("样式深色")
                    color: textColorSettingInput.text
                    font.pixelSize: regularFontSizeSetting.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Rectangle {
                    id: darkColorSettingInputArea
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    radius: elementRadiusSetting.value / 2
                    color: mediumColorSettingInput.text
                    TextInput {
                        id: darkColorSettingInput
                        anchors.fill: parent
                        text: themeConfig.value("darkColor")
                        clip: true
                        color: lightColorSettingInput.text
                        font.pixelSize: regularFontSizeSetting.value
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            Rectangle {
                id: mediumColorSettingArea
                anchors {
                    top: parent.top
                    right: parent.right
                }
                width: parent.width / 2
                height: regularFontSizeSetting.value * 2
                color: darkColorSettingInput.text
                Text {
                    id: mediumColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("样式中色")
                    color: textColorSettingInput.text
                    font.pixelSize: regularFontSizeSetting.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Rectangle {
                    id: mediumColorSettingInputArea
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    radius: elementRadiusSetting.value / 2
                    color: mediumColorSettingInput.text
                    TextInput {
                        id: mediumColorSettingInput
                        anchors.fill: parent
                        text: themeConfig.value("mediumColor")
                        clip: true
                        color: lightColorSettingInput.text
                        font.pixelSize: regularFontSizeSetting.value
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            Rectangle {
                id: brightColorSettingArea
                anchors.left: parent.left
                y: darkColorSettingArea.y + darkColorSettingArea.height + regularFontSizeSetting.value
                width: parent.width / 2
                height: regularFontSizeSetting.value * 2
                color: darkColorSettingInput.text
                Text {
                    id: brightColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("样式主色")
                    color: textColorSettingInput.text
                    font.pixelSize: regularFontSizeSetting.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Rectangle {
                    id: brightColorSettingInputArea
                    anchors {
                        right: parent.right
                    }
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    radius: elementRadiusSetting.value / 2
                    color: mediumColorSettingInput.text
                    TextInput {
                        id: brightColorSettingInput
                        anchors.fill: parent
                        text: themeConfig.value("brightColor")
                        clip: true
                        color: lightColorSettingInput.text
                        font.pixelSize: regularFontSizeSetting.value
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            Rectangle {
                id: textColorSettingArea
                anchors.right: parent.right
                y: mediumColorSettingArea.y + mediumColorSettingArea.height + regularFontSizeSetting.value
                width: parent.width / 2
                height: regularFontSizeSetting.value * 2
                color: darkColorSettingInput.text
                Text {
                    id: textColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("文本主色")
                    color: textColorSettingInput.text
                    font.pixelSize: regularFontSizeSetting.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Rectangle {
                    id: textColorSettingInputArea
                    anchors {
                        right: parent.right
                    }
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    radius: elementRadiusSetting.value / 2
                    color: mediumColorSettingInput.text
                    TextInput {
                        id: textColorSettingInput
                        anchors.fill: parent
                        text: themeConfig.value("textColor")
                        clip: true
                        color: lightColorSettingInput.text
                        font.pixelSize: regularFontSizeSetting.value
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            Rectangle {
                id: lightColorSettingArea
                anchors.left: parent.left
                y: brightColorSettingArea.y + brightColorSettingArea.height + regularFontSizeSetting.value
                width: parent.width / 2
                height: regularFontSizeSetting.value * 2
                color: darkColorSettingInput.text
                Text {
                    id: lightColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("文本亮色")
                    color: textColorSettingInput.text
                    font.pixelSize: regularFontSizeSetting.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Rectangle {
                    id: lightColorSettingInputArea
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    radius: elementRadiusSetting.value / 2
                    color: mediumColorSettingInput.text
                    TextInput {
                        id: lightColorSettingInput
                        anchors.fill: parent
                        text: themeConfig.value("lightColor")
                        clip: true
                        color: lightColorSettingInput.text
                        font.pixelSize: regularFontSizeSetting.value
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            Rectangle {
                id: shadowColorSettingArea
                anchors.right: parent.right
                y: textColorSettingArea.y + textColorSettingArea.height + regularFontSizeSetting.value
                width: parent.width / 2
                height: regularFontSizeSetting.value * 2
                color: darkColorSettingInput.text
                Text {
                    id: shadowColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("阴影主色")
                    color: textColorSettingInput.text
                    font.pixelSize: regularFontSizeSetting.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Rectangle {
                    id: shadowColorSettingInputArea
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    radius: elementRadiusSetting.value / 2
                    color: mediumColorSettingInput.text
                    TextInput {
                        id: shadowColorSettingInput
                        anchors.fill: parent
                        text: themeConfig.value("shadowColor")
                        clip: true
                        color: lightColorSettingInput.text
                        font.pixelSize: regularFontSizeSetting.value
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
        Rectangle {
            id: settingButton
            x: regularFontSizeSetting.value * 2
            y: colorSettingArea.y + colorSettingArea.height + regularFontSizeSetting.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.value / 2 * 5
            radius: elementRadiusSetting.value
            color: brightColorSettingInput.text
            opacity: .7
            NumberAnimation {
                id: settingButtonParallelAnimation
                target: settingButton
                property: "opacity"
                to: 1
                duration: animationTimeSetting.value
            }
            NumberAnimation {
                id: settingButtonParallelAnimationReverse
                target: settingButton
                property: "opacity"
                to: .7
                duration: animationTimeSetting.value
            }
            Text {
                id: settingButtonLabel
                anchors.centerIn: parent
                text: qsTr("保存设置")
                color: lightColorSettingInput.text
                font.pixelSize: {
                    return Math.floor(regularFontSizeSetting.value / 4 * 5);
                }
            }
            MouseArea {
                id: settingButtonMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    settingButtonParallelAnimationReverse.stop();
                    settingButtonParallelAnimation.start();
                }
                onExited: {
                    settingButtonParallelAnimation.stop();
                    settingButtonParallelAnimationReverse.start();
                }
                onClicked: {
                    themeConfig.setValue("windowRadius", windowRadiusSetting.value);
                    themeConfig.setValue("elementRedius", elementRadiusSetting.value);
                    themeConfig.setValue("regularFontSize", regularFontSizeSetting.value);
                    themeConfig.setValue("animationTime", animationTimeSetting.value);
                    themeConfig.setValue("darkColor", darkColorSettingInput.text);
                    themeConfig.setValue("mediumColor", mediumColorSettingInput.text);
                    themeConfig.setValue("brightColor", brightColorSettingInput.text);
                    themeConfig.setValue("lightColor", lightColorSettingInput.text);
                    themeConfig.setValue("textColor", textColorSettingInput.text);
                    themeConfig.setValue("shadowColor", shadowColorSettingInput.text);
                    themeConfig.sync();
                }
            }
        }
    }

    Component.onCompleted: {
        let res = false;
        if (themeConfig.value("windowRadius", "NULL") === "NULL") {
            themeConfig.setValue("windowRadius", themeConfig.windowRadius);
            res = true;
        }
        if (themeConfig.value("elementRedius", "NULL") === "NULL") {
            themeConfig.setValue("elementRedius", themeConfig.elementRedius);
            res = true;
        }
        if (themeConfig.value("regularFontSize", "NULL") === "NULL") {
            themeConfig.setValue("regularFontSize", themeConfig.regularFontSize);
            res = true;
        }
        if (themeConfig.value("animationTime", "NULL") === "NULL") {
            themeConfig.setValue("animationTime", themeConfig.animationTime);
            res = true;
        }
        if (themeConfig.value("darkColor", "NULL") === "NULL") {
            themeConfig.setValue("darkColor", themeConfig.darkColor);
            res = true;
        }
        if (themeConfig.value("mediumColor", "NULL") === "NULL") {
            themeConfig.setValue("mediumColor", themeConfig.mediumColor);
            res = true;
        }
        if (themeConfig.value("brightColor", "NULL") === "NULL") {
            themeConfig.setValue("brightColor", themeConfig.brightColor);
            res = true;
        }
        if (themeConfig.value("lightColor", "NULL") === "NULL") {
            themeConfig.setValue("lightColor", themeConfig.lightColor);
            res = true;
        }
        if (themeConfig.value("textColor", "NULL") === "NULL") {
            themeConfig.setValue("textColor", themeConfig.textColor);
            res = true;
        }
        if (themeConfig.value("shadowColor", "NULL") === "NULL") {
            themeConfig.setValue("shadowColor", themeConfig.shadowColor);
            res = true;
        }
        if (themeConfig.value("nerdFont", "NULL") === "NULL") {
            themeConfig.setValue("nerdFont", themeConfig.nerdFont);
            res = true;
        }
        themeConfig.sync();
    }

    Settings {
        id: themeConfig
        category: "themeProfile"
        property int windowRadius: 24
        property int elementRedius: 8
        property int regularFontSize: 16
        property int animationTime: 100
        property string darkColor: "#222831"
        property string mediumColor: "#393e46"
        property string brightColor: "#00adb5"
        property string lightColor: "#cbedde"
        property string textColor: "#687286"
        property string shadowColor: "#161821"
        property string nerdFont: "0xProto Nerd Font"
    }
}
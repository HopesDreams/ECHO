import QtCore
import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import com.tcpclient

Window {
    id: root

    property int windowRadius: windowRadiusSetting.value
    property int elementRedius: elementRadiusSetting.value
    property int regularFontSize: regularFontSizeSetting.value
    property int animationTime: animationTimeSetting.value

    width: {
        return root.regularFontSize * 24;
    }
    height: {
        return root.regularFontSize * 32;
    }
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

    TcpClient {
        id: client

        onConnected: {
            srcTestValue.text = "连接成功";
        }

        onDisconnected: {
            srcTestValue.text = "连接断开";
        }

        onMessageReceived: (message)=> {
        }

        onErrorOccurred: (error)=> {
            srcTestValue.text = "连接异常";
        }
    }

    DropShadow {
        anchors.fill: rootBack
        radius: {
            return root.regularFontSize / 4 * 3;
        }
        samples: {
            return root.regularFontSize;
        }
        color: {
            return themeConfig.value("shadowColor");
        }
        source: rootBack
    }

    Rectangle {
        id: rootBack
        anchors {
            fill: parent
            margins: {
                return root.regularFontSize / 2;
            }
        }
        radius: {
            return root.windowRadius / 2;
        }
        color: {
            return themeConfig.value("darkColor");
        }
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
            width: {
                return root.windowRadius > root.regularFontSize * 3 ? root.windowRadius : root.regularFontSize * 3;
            }
            height: width
            radius: {
                return root.elementRedius;
            }
            topLeftRadius: {
                return root.windowRadius;
            }
            color: {
                return themeConfig.value("darkColor");
            }
            ColorAnimation {
                id: settingParallelAnimation
                target: setting
                property: "color"
                to: themeConfig.value("brightColor")
                duration: root.animationTime
            }
            ColorAnimation {
                id: settingParallelAnimationReverse
                target: setting
                property: "color"
                to: themeConfig.value("darkColor")
                duration: root.animationTime
            }
            Text {
                id: settingLabel
                anchors {
                    top: parent.top
                    right: parent.right
                    bottom: parent.bottom
                }
                width: {
                    return parent.width + this.font.pixelSize / 4;
                }
                text: loginArea.visible ? qsTr("") : qsTr("󰮲")
                color: {
                    return themeConfig.value("textColor");
                }
                font.bold: true
                font.family: {
                    return themeConfig.value("nerdFont");
                }
                font.pixelSize: {
                    return Math.floor(root.windowRadius / 3 > root.regularFontSize * 2 ? root.windowRadius / 3 : root.regularFontSize * 2);
                }
                ColorAnimation {
                    id: settingLabelParallelAnimation
                    target: settingLabel
                    property: "color"
                    to: themeConfig.value("lightColor")
                    duration: root.animationTime
                }
                ColorAnimation {
                    id: settingLabelParallelAnimationReverse
                    target: settingLabel
                    property: "color"
                    to: themeConfig.value("textColor")
                    duration: root.animationTime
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
            width: {
                return root.windowRadius > root.regularFontSize * 3 ? root.windowRadius : root.regularFontSize * 3;
            }
            height: width
            radius: {
                return root.elementRedius;
            }
            topRightRadius: {
                return root.windowRadius;
            }
            color: {
                return themeConfig.value("darkColor");
            }
            ColorAnimation {
                id: exitParallelAnimation
                target: exit
                property: "color"
                to: themeConfig.value("brightColor")
                duration: root.animationTime
            }
            ColorAnimation {
                id: exitParallelAnimationReverse
                target: exit
                property: "color"
                to: themeConfig.value("darkColor")
                duration: root.animationTime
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
                color: {
                    return themeConfig.value("textColor");
                }
                font.bold: true
                font.pixelSize: {
                    return Math.floor(root.windowRadius / 2 > root.regularFontSize * 2 ? root.windowRadius / 2 : root.regularFontSize * 2);
                }
                ColorAnimation {
                    id: exitLabelParallelAnimation
                    target: exitLabel
                    property: "color"
                    to: themeConfig.value("lightColor")
                    duration: root.animationTime
                }
                ColorAnimation {
                    id: exitLabelParallelAnimationReverse
                    target: exitLabel
                    property: "color"
                    to: themeConfig.value("textColor")
                    duration: root.animationTime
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
        bottomLeftRadius: {
            return root.windowRadius;
        }
        bottomRightRadius: {
            return root.windowRadius;
        }
        color: {
            return themeConfig.value("darkColor");
        }
        Rectangle {
            id: srcBorder
            x: {
                return root.regularFontSize * 2;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize * 2;
            }
            radius: {
                return root.elementRedius;
            }
            color: {
                return srcInput.activeFocus ? themeConfig.value("brightColor") : themeConfig.value("darkColor");
            }
            Rectangle {
                id: srcArea
                anchors{
                    fill: parent
                    margins: 1
                }
                radius: {
                    return root.elementRedius;
                }
                color: {
                    return themeConfig.value("mediumColor");
                }
                TextInput {
                    id: srcInput
                    anchors.fill: parent
                    leftPadding: {
                        return root.regularFontSize / 2;
                    }
                    rightPadding: {
                        return root.regularFontSize / 2;
                    }
                    clip: true
                    color: {
                        return themeConfig.value("lightColor");
                    }
                    font.pixelSize: {
                        return root.regularFontSize;
                    }
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: srcInputPlaceholder
                        anchors.fill: parent
                        leftPadding: {
                            return root.regularFontSize / 2;
                        }
                        rightPadding: {
                            return root.regularFontSize / 2;
                        }
                        text: qsTr("于此键入服务地址")
                        color: {
                            return themeConfig.value("textColor");
                        }
                        font.pixelSize: {
                            return root.regularFontSize;
                        }
                        verticalAlignment: Text.AlignVCenter
                        visible: srcInput.length === 0 && !srcInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: srcTestArea
            x: {
                return root.regularFontSize * 2;
            }
            y: {
                return srcBorder.y + srcBorder.height + root.regularFontSize / 2;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize / 2 * 3;
            }
            color: {
                return themeConfig.value("darkColor");
            }
            Rectangle {
                id: srcTestButton
                anchors {
                    top: parent.top
                    left: parent.left
                    bottom: parent.bottom
                }
                width: {
                    return root.regularFontSize * 5;
                }
                radius: {
                    return root.elementRedius;
                }
                color: {
                    return themeConfig.value("brightColor");
                }
                opacity: .7
                NumberAnimation {
                    id: srcTestButtonParallelAnimation
                    target: srcTestButton
                    property: "opacity"
                    to: 1
                    duration: root.animationTime
                }
                NumberAnimation {
                    id: srcTestButtonParallelAnimationReverse
                    target: srcTestButton
                    property: "opacity"
                    to: .7
                    duration: root.animationTime
                }
                Text {
                    id: srcTestButtonLabel
                    anchors.fill: parent
                    text: qsTr("测试连接")
                    color: {
                        return themeConfig.value("lightColor");
                    }
                    font.bold: true
                    font.pixelSize: {
                        return Math.floor(root.regularFontSize / 4 * 3);
                    }
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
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
                color: {
                    return themeConfig.value("lightColor");
                }
                font.pixelSize: {
                    return Math.floor(root.regularFontSize / 4 * 3);
                }
                verticalAlignment: Text.AlignVCenter
            }
        }
        Rectangle {
            id: loginUserBorder
            x: {
                return root.regularFontSize * 2;
            }
            y: {
                return srcTestArea.y + srcTestArea.height + root.regularFontSize * 2;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize * 2;
            }
            radius: {
                return root.elementRedius;
            }
            color: {
                return loginUserInput.activeFocus ? themeConfig.value("brightColor") : themeConfig.value("darkColor");
            }
            Rectangle {
                id: loginUser
                anchors{
                    fill: parent
                    margins: 1
                }
                radius: {
                    return root.elementRedius;
                }
                color: {
                    return themeConfig.value("mediumColor");
                }
                TextInput {
                    id: loginUserInput
                    anchors.fill: parent
                    leftPadding: {
                        return root.regularFontSize / 2;
                    }
                    rightPadding: {
                        return root.regularFontSize / 2;
                    }
                    clip: true
                    color: {
                        return themeConfig.value("lightColor");
                    }
                    font.pixelSize: {
                        return root.regularFontSize;
                    }
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginUserInputPlaceholder
                        anchors.fill: parent
                        leftPadding: {
                            return root.regularFontSize / 2;
                        }
                        rightPadding: {
                            return root.regularFontSize / 2;
                        }
                        text: qsTr("于此键入账户")
                        color: {
                            return themeConfig.value("textColor");
                        }
                        font.pixelSize: {
                            return root.regularFontSize;
                        }
                        verticalAlignment: Text.AlignVCenter
                        visible: loginUserInput.length === 0 && !loginUserInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: loginPasswordBorder
            x: {
                return root.regularFontSize * 2;
            }
            y: {
                return loginUserBorder.y + loginUserBorder.height + root.regularFontSize / 2;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize * 2;
            }
            radius: {
                return root.elementRedius;
            }
            color: {
                return loginPasswordInput.activeFocus ? themeConfig.value("brightColor") : themeConfig.value("darkColor");
            }
            Rectangle {
                id: loginPassword
                anchors{
                    fill: parent
                    margins: 1
                }
                radius: {
                    return root.elementRedius;
                }
                color: {
                    return themeConfig.value("mediumColor");
                }
                TextInput {
                    id: loginPasswordInput
                    anchors.fill: parent
                    leftPadding: {
                        return root.regularFontSize / 2;
                    }
                    rightPadding: {
                        return root.regularFontSize / 2;
                    }
                    clip: true
                    echoMode: TextInput.Password
                    color: {
                        return themeConfig.value("lightColor");
                    }
                    font.pixelSize: {
                        return root.regularFontSize;
                    }
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginPasswordInputPlaceholder
                        anchors.fill: parent
                        leftPadding: {
                            return root.regularFontSize / 2;
                        }
                        rightPadding: {
                            return root.regularFontSize / 2;
                        }
                        text: qsTr("于此键入密码")
                        color: {
                            return themeConfig.value("textColor");
                        }
                        font.pixelSize: {
                            return root.regularFontSize;
                        }
                        verticalAlignment: Text.AlignVCenter
                        visible: loginPasswordInput.length === 0 && !loginPasswordInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: loginButton
            x: {
                return root.regularFontSize * 2;
            }
            y: {
                return loginPasswordBorder.y + loginPasswordBorder.height + root.regularFontSize * 1;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize / 2 * 5;
            }
            radius: {
                return root.elementRedius;
            }
            color: {
                return themeConfig.value("brightColor");
            }
            opacity: .7
            NumberAnimation {
                id: loginButtonParallelAnimation
                target: loginButton
                property: "opacity"
                to: 1
                duration: root.animationTime
            }
            NumberAnimation {
                id: loginButtonParallelAnimationReverse
                target: loginButton
                property: "opacity"
                to: .7
                duration: root.animationTime
            }
            Text {
                id: loginButtonLabel
                anchors.fill: parent
                text: qsTr("登录")
                color: {
                    return themeConfig.value("lightColor");
                }
                font.bold: true
                font.pixelSize: {
                    return Math.floor(root.regularFontSize / 4 * 5);
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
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
            x: {
                return root.regularFontSize * 2;
            }
            y: {
                return loginButton.y + loginButton.height + root.regularFontSize * 2;
            }
            width: parent.width / 2 - x
            height: {
                return root.regularFontSize;
            }
            text: qsTr("扫码登录")
            color: {
                return themeConfig.value("brightColor");
            }
            font.pixelSize: {
                return root.regularFontSize;
            }
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: .7
            MouseArea {
                id: leftLinkMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    leftLink.opacity = 1;
                }
                onExited: {
                    leftLink.opacity = .7;
                }
                onClicked: {
                }
            }
        }
        Text {
            id: rightLink
            x: parent.width / 2
            y: {
                return loginButton.y + loginButton.height + root.regularFontSize * 2;
            }
            width: x - leftLink.x
            height: {
                return root.regularFontSize;
            }
            text: qsTr("注册账户")
            color: {
                return themeConfig.value("brightColor");
            }
            font.pixelSize: {
                return root.regularFontSize;
            }
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: .7
            MouseArea {
                id: rightLinkMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    rightLink.opacity = 1;
                }
                onExited: {
                    rightLink.opacity = .7;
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
        y: parent.height / 4
        height: parent.height - y - rootBack.anchors.margins
        bottomLeftRadius: {
            return root.windowRadius;
        }
        bottomRightRadius: {
            return root.windowRadius;
        }
        color: {
            return themeConfig.value("darkColor");
        }
        Rectangle {
            id: windowRadiusSettingArea
            x: {
                return root.regularFontSize * 2;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize * 2;
            }
            radius: {
                return root.elementRedius;
            }
            color: {
                return srcInput.activeFocus ? themeConfig.value("brightColor") : themeConfig.value("darkColor");
            }
            Slider {
                id: windowRadiusSetting
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                height: parent.height / 2
                to: 64
                value: {
                    return themeConfig.value("windowRadius");
                }
                stepSize: 1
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
                color: {
                    return themeConfig.value("textColor");
                }
                font.pixelSize: {
                    return root.regularFontSize;
                }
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
                color: {
                    return themeConfig.value("textColor");
                }
                font.pixelSize: {
                    return root.regularFontSize;
                }
            }
        }
        Rectangle {
            id: elementRadiusSettingArea
            x: {
                return root.regularFontSize * 2;
            }
            y: {
                return windowRadiusSettingArea.y + windowRadiusSettingArea.height + root.regularFontSize * 2;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize * 2;
            }
            radius: {
                return root.elementRedius;
            }
            color: {
                return srcInput.activeFocus ? themeConfig.value("brightColor") : themeConfig.value("darkColor");
            }
            Slider {
                id: elementRadiusSetting
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                height: parent.height / 2
                to: windowRadiusSetting.value / 2
                value: {
                    return themeConfig.value("elementRedius");
                }
                stepSize: 1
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
                color: {
                    return themeConfig.value("textColor");
                }
                font.pixelSize: {
                    return root.regularFontSize;
                }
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
                color: {
                    return themeConfig.value("textColor");
                }
                font.pixelSize: {
                    return root.regularFontSize;
                }
            }
        }
        Rectangle {
            id: regularFontSizeSettingArea
            x: {
                return root.regularFontSize * 2;
            }
            y: {
                return elementRadiusSettingArea.y + elementRadiusSettingArea.height + root.regularFontSize * 2;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize * 2;
            }
            radius: {
                return root.elementRedius;
            }
            color: {
                return srcInput.activeFocus ? themeConfig.value("brightColor") : themeConfig.value("darkColor");
            }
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
                value: {
                    return themeConfig.value("regularFontSize");
                }
                stepSize: 1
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
                color: {
                    return themeConfig.value("textColor");
                }
                font.pixelSize: {
                    return root.regularFontSize;
                }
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
                color: {
                    return themeConfig.value("textColor");
                }
                font.pixelSize: {
                    return root.regularFontSize;
                }
            }
        }
        Rectangle {
            id: animationTimeSettingArea
            x: {
                return root.regularFontSize * 2;
            }
            y: {
                return regularFontSizeSettingArea.y + regularFontSizeSettingArea.height + root.regularFontSize * 2;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize * 2;
            }
            radius: {
                return root.elementRedius;
            }
            color: {
                return srcInput.activeFocus ? themeConfig.value("brightColor") : themeConfig.value("darkColor");
            }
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
                value: {
                    return themeConfig.value("animationTime");
                }
                stepSize: 50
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
                color: {
                    return themeConfig.value("textColor");
                }
                font.pixelSize: {
                    return root.regularFontSize;
                }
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
                color: {
                    return themeConfig.value("textColor");
                }
                font.pixelSize: {
                    return root.regularFontSize;
                }
            }
        }
        Rectangle {
            id: settingButton
            x: {
                return root.regularFontSize * 2;
            }
            y: {
                return animationTimeSettingArea.y + animationTimeSettingArea.height + root.regularFontSize * 2;
            }
            width: parent.width - x * 2
            height: {
                return root.regularFontSize / 2 * 5;
            }
            radius: {
                return root.elementRedius;
            }
            color: {
                return themeConfig.value("brightColor");
            }
            opacity: .7
            NumberAnimation {
                id: settingButtonParallelAnimation
                target: settingButton
                property: "opacity"
                to: 1
                duration: root.animationTime
            }
            NumberAnimation {
                id: settingButtonParallelAnimationReverse
                target: settingButton
                property: "opacity"
                to: .7
                duration: root.animationTime
            }
            Text {
                id: settingButtonLabel
                anchors.fill: parent
                text: qsTr("保存设置")
                color: {
                    return themeConfig.value("lightColor");
                }
                font.pixelSize: {
                    return Math.floor(root.regularFontSize / 4 * 5);
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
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
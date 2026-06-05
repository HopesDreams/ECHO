import QtCore
import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects

Window {
    id: root
    width: {
        return themeConfig.value("regularFontSize") * 24;
    }
    height: {
        return themeConfig.value("regularFontSize") * 32;
    }
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

    DropShadow {
        anchors.fill: rootBack
        radius: {
            return themeConfig.value("regularFontSize") / 4 * 3;
        }
        samples: {
            return themeConfig.value("regularFontSize");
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
                return themeConfig.value("regularFontSize") / 2;
            }
        }
        radius: {
            return themeConfig.value("windowRadius") / 2;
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
                return themeConfig.value("windowRadius") > themeConfig.value("regularFontSize") * 3 ? themeConfig.value("windowRadius") : themeConfig.value("regularFontSize") * 3;
            }
            height: width
            radius: {
                return themeConfig.value("elementRedius");
            }
            topLeftRadius: {
                return themeConfig.value("windowRadius");
            }
            color: {
                return themeConfig.value("darkColor");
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
                    return Math.floor(themeConfig.value("windowRadius") / 3 > themeConfig.value("regularFontSize") * 2 ? themeConfig.value("windowRadius") / 3 : themeConfig.value("regularFontSize") * 2);
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: settingMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    setting.color = themeConfig.value("brightColor");
                    settingLabel.color = themeConfig.value("lightColor")
                }
                onExited: {
                    setting.color = themeConfig.value("darkColor");
                    settingLabel.color = themeConfig.value("textColor");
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
                return themeConfig.value("windowRadius") > themeConfig.value("regularFontSize") * 3 ? themeConfig.value("windowRadius") : themeConfig.value("regularFontSize") * 3;
            }
            height: width
            radius: {
                return themeConfig.value("elementRedius");
            }
            topRightRadius: {
                return themeConfig.value("windowRadius");
            }
            color: {
                return themeConfig.value("darkColor");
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
                    return Math.floor(themeConfig.value("windowRadius") / 2 > themeConfig.value("regularFontSize") * 2 ? themeConfig.value("windowRadius") / 2 : themeConfig.value("regularFontSize") * 2);
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: exitMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    exit.color = themeConfig.value("brightColor");
                    exitLabel.color = themeConfig.value("lightColor")
                }
                onExited: {
                    exit.color = themeConfig.value("darkColor");
                    exitLabel.color = themeConfig.value("textColor");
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
            return themeConfig.value("windowRadius");
        }
        bottomRightRadius: {
            return themeConfig.value("windowRadius");
        }
        color: {
            return themeConfig.value("darkColor");
        }
        Rectangle {
            id: srcBorder
            x: {
                return themeConfig.value("regularFontSize") * 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize") * 2;
            }
            radius: {
                return themeConfig.value("elementRedius");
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
                    return themeConfig.value("elementRedius");
                }
                color: {
                    return themeConfig.value("mediumColor");
                }
                TextInput {
                    id: srcInput
                    anchors.fill: parent
                    leftPadding: {
                        return themeConfig.value("regularFontSize") / 2;
                    }
                    rightPadding: {
                        return themeConfig.value("regularFontSize") / 2;
                    }
                    clip: true
                    color: {
                        return themeConfig.value("lightColor");
                    }
                    font.pixelSize: {
                        return themeConfig.value("regularFontSize");
                    }
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: srcInputPlaceholder
                        anchors.fill: parent
                        leftPadding: {
                            return themeConfig.value("regularFontSize") / 2;
                        }
                        rightPadding: {
                            return themeConfig.value("regularFontSize") / 2;
                        }
                        text: qsTr("于此键入服务地址")
                        color: {
                            return themeConfig.value("textColor");
                        }
                        font.pixelSize: {
                            return themeConfig.value("regularFontSize");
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
                return themeConfig.value("regularFontSize") * 2;
            }
            y: {
                return srcBorder.y + srcBorder.height + themeConfig.value("regularFontSize") / 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize") / 2 * 3;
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
                    return themeConfig.value("regularFontSize") * 5;
                }
                radius: {
                    return themeConfig.value("elementRedius");
                }
                color: {
                    return themeConfig.value("brightColor");
                }
                opacity: .7
                Text {
                    id: srcTestButtonLabel
                    anchors.fill: parent
                    text: qsTr("测试连接")
                    color: {
                        return themeConfig.value("lightColor");
                    }
                    font.pixelSize: {
                        return Math.floor(themeConfig.value("regularFontSize") / 4 * 3);
                    }
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                MouseArea {
                    id: srcTestButtonMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                        srcTestButton.opacity = 1
                    }
                    onExited: {
                        srcTestButton.opacity = .7
                    }
                    onClicked: {
                        if (srcInput.length === 0) srcInput.focus = true;
                        else {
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
                    return Math.floor(themeConfig.value("regularFontSize") / 4 * 3);
                }
                verticalAlignment: Text.AlignVCenter
            }
        }
        Rectangle {
            id: loginUserBorder
            x: {
                return themeConfig.value("regularFontSize") * 2;
            }
            y: {
                return srcTestArea.y + srcTestArea.height + themeConfig.value("regularFontSize") * 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize") * 2;
            }
            radius: {
                return themeConfig.value("elementRedius");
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
                    return themeConfig.value("elementRedius");
                }
                color: {
                    return themeConfig.value("mediumColor");
                }
                TextInput {
                    id: loginUserInput
                    anchors.fill: parent
                    leftPadding: {
                        return themeConfig.value("regularFontSize") / 2;
                    }
                    rightPadding: {
                        return themeConfig.value("regularFontSize") / 2;
                    }
                    clip: true
                    color: {
                        return themeConfig.value("lightColor");
                    }
                    font.pixelSize: {
                        return themeConfig.value("regularFontSize");
                    }
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginUserInputPlaceholder
                        anchors.fill: parent
                        leftPadding: {
                            return themeConfig.value("regularFontSize") / 2;
                        }
                        rightPadding: {
                            return themeConfig.value("regularFontSize") / 2;
                        }
                        text: qsTr("于此键入账户")
                        color: {
                            return themeConfig.value("textColor");
                        }
                        font.pixelSize: {
                            return themeConfig.value("regularFontSize");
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
                return themeConfig.value("regularFontSize") * 2;
            }
            y: {
                return loginUserBorder.y + loginUserBorder.height + themeConfig.value("regularFontSize") / 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize") * 2;
            }
            radius: {
                return themeConfig.value("elementRedius");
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
                    return themeConfig.value("elementRedius");
                }
                color: {
                    return themeConfig.value("mediumColor");
                }
                TextInput {
                    id: loginPasswordInput
                    anchors.fill: parent
                    leftPadding: {
                        return themeConfig.value("regularFontSize") / 2;
                    }
                    rightPadding: {
                        return themeConfig.value("regularFontSize") / 2;
                    }
                    clip: true
                    echoMode: TextInput.Password
                    color: {
                        return themeConfig.value("lightColor");
                    }
                    font.pixelSize: {
                        return themeConfig.value("regularFontSize");
                    }
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginPasswordInputPlaceholder
                        anchors.fill: parent
                        leftPadding: {
                            return themeConfig.value("regularFontSize") / 2;
                        }
                        rightPadding: {
                            return themeConfig.value("regularFontSize") / 2;
                        }
                        text: qsTr("于此键入密码")
                        color: {
                            return themeConfig.value("textColor");
                        }
                        font.pixelSize: {
                            return themeConfig.value("regularFontSize");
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
                return themeConfig.value("regularFontSize") * 2;
            }
            y: {
                return loginPasswordBorder.y + loginPasswordBorder.height + themeConfig.value("regularFontSize") * 1;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize") / 2 * 5;
            }
            radius: {
                return themeConfig.value("elementRedius");
            }
            color: {
                return themeConfig.value("brightColor");
            }
            opacity: .7
            Text {
                id: loginButtonLabel
                anchors.fill: parent
                text: qsTr("登录")
                color: {
                    return themeConfig.value("lightColor");
                }
                font.pixelSize: {
                    return Math.floor(themeConfig.value("regularFontSize") / 4 * 5);
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: loginButtonMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    loginButton.opacity = 1
                }
                onExited: {
                    loginButton.opacity = .7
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
                return themeConfig.value("regularFontSize") * 2;
            }
            y: {
                return loginButton.y + loginButton.height + themeConfig.value("regularFontSize") * 2;
            }
            width: parent.width / 2 - x
            height: {
                return themeConfig.value("regularFontSize");
            }
            text: qsTr("扫码登录")
            color: {
                return themeConfig.value("brightColor");
            }
            font.pixelSize: {
                return themeConfig.value("regularFontSize");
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
                return loginButton.y + loginButton.height + themeConfig.value("regularFontSize") * 2;
            }
            width: x - leftLink.x
            height: {
                return themeConfig.value("regularFontSize");
            }
            text: qsTr("注册账户")
            color: {
                return themeConfig.value("brightColor");
            }
            font.pixelSize: {
                return themeConfig.value("regularFontSize");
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
            return themeConfig.value("windowRadius");
        }
        bottomRightRadius: {
            return themeConfig.value("windowRadius");
        }
        color: {
            return themeConfig.value("darkColor");
        }
        Rectangle {
            id: windowRadiusSettingArea
            x: {
                return themeConfig.value("regularFontSize") * 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize") * 2;
            }
            radius: {
                return themeConfig.value("elementRedius");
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
                    return themeConfig.value("regularFontSize");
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
                    return themeConfig.value("regularFontSize");
                }
            }
        }
        Rectangle {
            id: elementRadiusSettingArea
            x: {
                return themeConfig.value("regularFontSize") * 2;
            }
            y: {
                return windowRadiusSettingArea.y + windowRadiusSettingArea.height + themeConfig.value("regularFontSize") * 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize") * 2;
            }
            radius: {
                return themeConfig.value("elementRedius");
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
                    return themeConfig.value("regularFontSize");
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
                    return themeConfig.value("regularFontSize");
                }
            }
        }
        Rectangle {
            id: regularFontSizeSettingArea
            x: {
                return themeConfig.value("regularFontSize") * 2;
            }
            y: {
                return elementRadiusSettingArea.y + elementRadiusSettingArea.height + themeConfig.value("regularFontSize") * 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize") * 2;
            }
            radius: {
                return themeConfig.value("elementRedius");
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
                    return themeConfig.value("regularFontSize");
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
                    return themeConfig.value("regularFontSize");
                }
            }
        }
        Rectangle {
            id: settingButton
            x: {
                return themeConfig.value("regularFontSize") * 2;
            }
            y: {
                return regularFontSizeSettingArea.y + regularFontSizeSettingArea.height + themeConfig.value("regularFontSize") * 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize") / 2 * 5;
            }
            radius: {
                return themeConfig.value("elementRedius");
            }
            color: {
                return themeConfig.value("brightColor");
            }
            opacity: .7
            Text {
                id: settingButtonLabel
                anchors.fill: parent
                text: qsTr("保存设置(下次启动生效)")
                color: {
                    return themeConfig.value("lightColor");
                }
                font.pixelSize: {
                    return Math.floor(themeConfig.value("regularFontSize") / 4 * 5);
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: settingButtonMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    settingButton.opacity = 1
                }
                onExited: {
                    settingButton.opacity = .7
                }
                onClicked: {
                    themeConfig.setValue("windowRadius", windowRadiusSetting.value);
                    themeConfig.setValue("elementRedius", elementRadiusSetting.value);
                    themeConfig.setValue("regularFontSize", regularFontSizeSetting.value);
                    themeConfig.sync();
                }
            }
        }
    }

    Component.onCompleted: {
        if (themeConfig.value("windowRadius", "NULL") === "NULL")
            themeConfig.setValue("windowRadius", themeConfig.windowRadius);
        if (themeConfig.value("elementRedius", "NULL") === "NULL")
            themeConfig.setValue("elementRedius", themeConfig.elementRedius);
        if (themeConfig.value("regularFontSize", "NULL") === "NULL")
            themeConfig.setValue("regularFontSize", themeConfig.regularFontSize);
        if (themeConfig.value("darkColor", "NULL") === "NULL")
            themeConfig.setValue("darkColor", themeConfig.darkColor);
        if (themeConfig.value("mediumColor", "NULL") === "NULL")
            themeConfig.setValue("mediumColor", themeConfig.mediumColor);
        if (themeConfig.value("brightColor", "NULL") === "NULL")
            themeConfig.setValue("brightColor", themeConfig.brightColor);
        if (themeConfig.value("lightColor", "NULL") === "NULL")
            themeConfig.setValue("lightColor", themeConfig.lightColor);
        if (themeConfig.value("textColor", "NULL") === "NULL")
            themeConfig.setValue("textColor", themeConfig.textColor);
        if (themeConfig.value("shadowColor", "NULL") === "NULL")
            themeConfig.setValue("shadowColor", themeConfig.shadowColor);
        if (themeConfig.value("nerdFont", "NULL") === "NULL")
            themeConfig.setValue("nerdFont", themeConfig.nerdFont);
        themeConfig.sync();
    }

    Settings {
        id: themeConfig
        category: "themeProfile"
        property int windowRadius: 24
        property int elementRedius: 8
        property int regularFontSize: 16
        property string darkColor: "#222831"
        property string mediumColor: "#393e46"
        property string brightColor: "#00adb5"
        property string lightColor: "#cbedde"
        property string textColor: "#687286"
        property string shadowColor: "#161821"
        property string nerdFont: "0xProto Nerd Font"
    }
}

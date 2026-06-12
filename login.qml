import QtCore
import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import com.tcpclient

import "qrc:/"

Window {
    id: root
    width: regularFontSizeSetting.sliderBody.value * 24
    height: regularFontSizeSetting.sliderBody.value * 32
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

    TcpClient {
        id: client

        onConnected: {
            srcTestValue.text = qsTr("连接成功");
        }

        onDisconnected: {
        }

        onMessageReceived: (message)=> {
        }

        onErrorOccurred: (error)=> {
            srcTestValue.text = qsTr("连接异常");
        }
    }

    DropShadow {
        anchors.fill: rootBack
        radius: regularFontSizeSetting.sliderBody.value / 4 * 3
        samples: regularFontSizeSetting.sliderBody.value
        color: shadowColorSettingInput.textInput.text
        source: rootBack
    }

    Rectangle {
        id: rootBack
        anchors {
            fill: parent
            margins: regularFontSizeSetting.sliderBody.value / 2
        }
        radius: windowRadiusSetting.sliderBody.value / 2
        color: darkColorSettingInput.textInput.text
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
            width: windowRadiusSetting.sliderBody.value > regularFontSizeSetting.sliderBody.value * 3 ? windowRadiusSetting.sliderBody.value : regularFontSizeSetting.sliderBody.value * 3
            height: width
            radius: elementRadiusSetting.sliderBody.value
            topLeftRadius: windowRadiusSetting.sliderBody.value
            color: darkColorSettingInput.textInput.text
            ColorAnimation {
                id: settingParallelAnimation
                target: setting
                property: "color"
                to: brightColorSettingInput.textInput.text
                duration: animationTimeSetting.sliderBody.value
            }
            ColorAnimation {
                id: settingParallelAnimationReverse
                target: setting
                property: "color"
                to: darkColorSettingInput.textInput.text
                duration: animationTimeSetting.sliderBody.value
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
                color: textColorSettingInput.textInput.text
                font.bold: true
                font.family: themeConfig.value("nerdFont")
                font.pixelSize: {
                    return Math.floor(windowRadiusSetting.sliderBody.value / 3 > regularFontSizeSetting.sliderBody.value * 2 ? windowRadiusSetting.sliderBody.value / 3 : regularFontSizeSetting.sliderBody.value * 2);
                }
                ColorAnimation {
                    id: settingLabelParallelAnimation
                    target: settingLabel
                    property: "color"
                    to: lightColorSettingInput.textInput.text
                    duration: animationTimeSetting.sliderBody.value
                }
                ColorAnimation {
                    id: settingLabelParallelAnimationReverse
                    target: settingLabel
                    property: "color"
                    to: textColorSettingInput.textInput.text
                    duration: animationTimeSetting.sliderBody.value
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
                    if (loginArea.visible) {
                        settingArea.visible = true;
                    } else {
                        settingArea.visible = false;
                        qrCodeLoginArea.visible = false;
                        signArea.visible = false;
                    }
                    loginArea.visible = (!loginArea.visible);
                }
            }
        }

        Rectangle {
            id: exit
            anchors {
                top: parent.top
                right: parent.right
            }
            width: windowRadiusSetting.sliderBody.value > regularFontSizeSetting.sliderBody.value * 3 ? windowRadiusSetting.sliderBody.value : regularFontSizeSetting.sliderBody.value * 3
            height: width
            radius: elementRadiusSetting.sliderBody.value
            topRightRadius: windowRadiusSetting.sliderBody.value
            color: darkColorSettingInput.textInput.text
            ColorAnimation {
                id: exitParallelAnimation
                target: exit
                property: "color"
                to: brightColorSettingInput.textInput.text
                duration: animationTimeSetting.sliderBody.value
            }
            ColorAnimation {
                id: exitParallelAnimationReverse
                target: exit
                property: "color"
                to: darkColorSettingInput.textInput.text
                duration: animationTimeSetting.sliderBody.value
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
                color: textColorSettingInput.textInput.text
                font.bold: true
                font.pixelSize: {
                    return Math.floor(windowRadiusSetting.sliderBody.value / 2 > regularFontSizeSetting.sliderBody.value * 2 ? windowRadiusSetting.sliderBody.value / 2 : regularFontSizeSetting.sliderBody.value * 2);
                }
                ColorAnimation {
                    id: exitLabelParallelAnimation
                    target: exitLabel
                    property: "color"
                    to: lightColorSettingInput.textInput.text
                    duration: animationTimeSetting.sliderBody.value
                }
                ColorAnimation {
                    id: exitLabelParallelAnimationReverse
                    target: exitLabel
                    property: "color"
                    to: textColorSettingInput.textInput.text
                    duration: animationTimeSetting.sliderBody.value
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
        bottomLeftRadius: windowRadiusSetting.sliderBody.value
        bottomRightRadius: windowRadiusSetting.sliderBody.value
        color: darkColorSettingInput.textInput.text
        TextInputItem {
            id: srcInput
            textInputItemRadius: elementRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.textInput.text
            textInputItemDefaultBorderColor: darkColorSettingInput.textInput.text
            textInputItemBackgroundColor: mediumColorSettingInput.textInput.text
            textInputItemTextColor: lightColorSettingInput.textInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入服务地址")
            textInputItemPlaceholderColor: textColorSettingInput.textInput.text
            x: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        Rectangle {
            id: srcTestArea
            x: regularFontSizeSetting.sliderBody.value * 2
            y: srcInput.y + srcInput.height + regularFontSizeSetting.sliderBody.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value / 2 * 3
            color: darkColorSettingInput.textInput.text
            ButtonItem {
                id: srcTestButton
                buttonItemRadius: elementRadiusSetting.sliderBody.value
                buttonItemBackgroundColor: brightColorSettingInput.textInput.text
                buttonItemAnimationTime: animationTimeSetting.sliderBody.value
                buttonItemLabelText: qsTr("测试连接")
                buttonItemLabelColor: lightColorSettingInput.textInput.text
                buttonItemLabelSize: {
                    return Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 3);
                }
                function buttonItemClick() {
                    if (srcInput.textInput.length === 0) srcInput.textInput.focus = true;
                    else {
                        client.disconnectFromHost();
                        srcTestValue.text = qsTr("测试中");
                        let srcHost = srcInput.textInput.text.substring(0, srcInput.textInput.text.indexOf(":"));
                        let srcPort = srcInput.textInput.text.substring(srcInput.textInput.text.indexOf(":") + 1, srcInput.textInput.text.length);
                        client.connectToHost(srcHost, srcPort);
                    }
                }
                x: regularFontSizeSetting.sliderBody.value * 2
                y: loginPasswordInput.y + loginPasswordInput.height + regularFontSizeSetting.sliderBody.value
                anchors {
                    top: parent.top
                    left: parent.left
                    bottom: parent.bottom
                }
                width: regularFontSizeSetting.sliderBody.value * 5
            }
            Text {
                id: srcTestValue
                anchors {
                    top: parent.top
                    right: parent.right
                    bottom: parent.bottom
                }
                text: qsTr("尚未测试")
                color: lightColorSettingInput.textInput.text
                font.pixelSize: {
                    return Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 3);
                }
                verticalAlignment: Text.AlignVCenter
            }
        }
        TextInputItem {
            id: loginUserInput
            textInputItemRadius: elementRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.textInput.text
            textInputItemDefaultBorderColor: darkColorSettingInput.textInput.text
            textInputItemBackgroundColor: mediumColorSettingInput.textInput.text
            textInputItemTextColor: lightColorSettingInput.textInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入账户")
            textInputItemPlaceholderColor: textColorSettingInput.textInput.text
            x: regularFontSizeSetting.sliderBody.value * 2
            y: srcTestArea.y + srcTestArea.height + regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        TextInputItem {
            id: loginPasswordInput
            textInputItemRadius: elementRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.textInput.text
            textInputItemDefaultBorderColor: darkColorSettingInput.textInput.text
            textInputItemBackgroundColor: mediumColorSettingInput.textInput.text
            textInputItemTextColor: lightColorSettingInput.textInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入密码")
            textInputItemPlaceholderColor: textColorSettingInput.textInput.text
            x: regularFontSizeSetting.sliderBody.value * 2
            y: loginUserInput.y + loginUserInput.height + regularFontSizeSetting.sliderBody.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        ButtonItem {
            id: loginButton
            buttonItemRadius: elementRadiusSetting.sliderBody.value
            buttonItemBackgroundColor: brightColorSettingInput.textInput.text
            buttonItemAnimationTime: animationTimeSetting.sliderBody.value
            buttonItemLabelText: qsTr("登录")
            buttonItemLabelColor: lightColorSettingInput.textInput.text
            buttonItemLabelSize: {
                return Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 5);
            }
            function buttonItemClick() {
                if (!srcInput.textInput.focus && !loginUserInput.textInput.focus && !loginPasswordInput.textInput.focus)
                    if (srcInput.textInput.length === 0) srcInput.textInput.focus = true;
                    else if (loginUserInput.textInput.length === 0) loginUserInput.textInput.focus = true;
                    else if (loginPasswordInput.textInput.length === 0) loginPasswordInput.textInput.focus = true;
                    else {
                    }
            }
            x: regularFontSizeSetting.sliderBody.value * 2
            y: loginPasswordInput.y + loginPasswordInput.height + regularFontSizeSetting.sliderBody.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value / 2 * 5
        }
        LinkItem {
            id: leftLink
            x: regularFontSizeSetting.sliderBody.value * 2
            y: loginButton.y + loginButton.height + regularFontSizeSetting.sliderBody.value * 2
            width: parent.width / 2 - x
            height: regularFontSizeSetting.sliderBody.value
            labelText: qsTr("扫码登录")
            labelColor: brightColorSettingInput.textInput.text
            labelSize: regularFontSizeSetting.sliderBody.value
            animationTime: animationTimeSetting.sliderBody.value
            function linkItemClick() {
                qrCodeLoginArea.visible = true;
                loginArea.visible = false;
                settingArea.visible = false;
                signArea.visible = false;
            }
        }
        LinkItem {
            id: rightLink
            x: parent.width / 2
            y: loginButton.y + loginButton.height + regularFontSizeSetting.sliderBody.value * 2
            width: signLeftLink.width
            height: regularFontSizeSetting.sliderBody.value
            labelText: qsTr("注册账户")
            labelColor: brightColorSettingInput.textInput.text
            labelSize: regularFontSizeSetting.sliderBody.value
            animationTime: animationTimeSetting.sliderBody.value
            function linkItemClick() {
                signArea.visible = true;
                loginArea.visible = false;
                settingArea.visible = false;
                qrCodeLoginArea.visible = false;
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
        bottomLeftRadius: windowRadiusSetting.sliderBody.value
        bottomRightRadius: windowRadiusSetting.sliderBody.value
        color: darkColorSettingInput.textInput.text
        SliderItem {
            id: windowRadiusSetting
            sliderItemRadius: elementRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: darkColorSettingInput.textInput.text
            sliderItemTo: 64
            sliderItemValue: themeConfig.value("windowRadius", themeConfig.windowRadius)
            sliderItemStepSize: 1
            sliderItemColor: mediumColorSettingInput.textInput.text
            sliderItemHandleColor: textColorSettingInput.textInput.text
            sliderItemLabelText: qsTr("窗口圆角尺寸")
            sliderItemLabelColor: textColorSettingInput.textInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            x: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: elementRadiusSetting
            sliderItemRadius: elementRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: darkColorSettingInput.textInput.text
            sliderItemTo: windowRadiusSetting.sliderBody.value / 2
            sliderItemValue: themeConfig.value("elementRedius", themeConfig.elementRedius)
            sliderItemStepSize: 1
            sliderItemColor: mediumColorSettingInput.textInput.text
            sliderItemHandleColor: textColorSettingInput.textInput.text
            sliderItemLabelText: qsTr("元素圆角尺寸")
            sliderItemLabelColor: textColorSettingInput.textInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            x: regularFontSizeSetting.sliderBody.value * 2
            y: windowRadiusSetting.y + windowRadiusSetting.height + regularFontSizeSetting.sliderBody.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: regularFontSizeSetting
            sliderItemRadius: elementRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: darkColorSettingInput.textInput.text
            sliderItemFrom: 8
            sliderItemTo: 24
            sliderItemValue: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
            sliderItemStepSize: 1
            sliderItemColor: mediumColorSettingInput.textInput.text
            sliderItemHandleColor: textColorSettingInput.textInput.text
            sliderItemLabelText: qsTr("基准字体大小")
            sliderItemLabelColor: textColorSettingInput.textInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            x: regularFontSizeSetting.sliderBody.value * 2
            y: elementRadiusSetting.y + elementRadiusSetting.height + regularFontSizeSetting.sliderBody.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: animationTimeSetting
            sliderItemRadius: elementRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: darkColorSettingInput.textInput.text
            sliderItemFrom: 0
            sliderItemTo: 3000
            sliderItemValue: themeConfig.value("animationTime", themeConfig.animationTime)
            sliderItemStepSize: 50
            sliderItemColor: mediumColorSettingInput.textInput.text
            sliderItemHandleColor: textColorSettingInput.textInput.text
            sliderItemLabelText: qsTr("动画过渡时间")
            sliderItemLabelColor: textColorSettingInput.textInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            x: regularFontSizeSetting.sliderBody.value * 2
            y: regularFontSizeSetting.y + regularFontSizeSetting.height + regularFontSizeSetting.sliderBody.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        Rectangle {
            id: colorSettingArea
            x: regularFontSizeSetting.sliderBody.value * 2
            y: animationTimeSetting.y + animationTimeSetting.height + regularFontSizeSetting.sliderBody.value;
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 8
            color: darkColorSettingInput.textInput.text
            Rectangle {
                id: darkColorSettingArea
                anchors {
                    top: parent.top
                    left: parent.left
                }
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: darkColorSettingInput.textInput.text
                Text {
                    id: darkColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("样式深色")
                    color: textColorSettingInput.textInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                TextInputItem {
                    id: darkColorSettingInput
                    textInputItemRadius: elementRadiusSetting.sliderBody.value
                    textInputItemFocusBorderColor: brightColorSettingInput.textInput.text
                    textInputItemDefaultBorderColor: darkColorSettingInput.textInput.text
                    textInputItemBackgroundColor: mediumColorSettingInput.textInput.text
                    textInputItemText: themeConfig.value("darkColor", themeConfig.darkColor)
                    textInputItemTextColor: lightColorSettingInput.textInput.text
                    textInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    textInputItemPlaceholderText: qsTr("#xxxxxx")
                    textInputItemPlaceholderColor: textColorSettingInput.textInput.text
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                }
            }
            Rectangle {
                id: mediumColorSettingArea
                anchors {
                    top: parent.top
                    right: parent.right
                }
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: darkColorSettingInput.textInput.text
                Text {
                    id: mediumColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("样式中色")
                    color: textColorSettingInput.textInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                TextInputItem {
                    id: mediumColorSettingInput
                    textInputItemRadius: elementRadiusSetting.sliderBody.value
                    textInputItemFocusBorderColor: brightColorSettingInput.textInput.text
                    textInputItemDefaultBorderColor: darkColorSettingInput.textInput.text
                    textInputItemBackgroundColor: mediumColorSettingInput.textInput.text
                    textInputItemText: themeConfig.value("mediumColor", themeConfig.mediumColor)
                    textInputItemTextColor: lightColorSettingInput.textInput.text
                    textInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    textInputItemPlaceholderText: qsTr("#xxxxxx")
                    textInputItemPlaceholderColor: textColorSettingInput.textInput.text
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                }
            }
            Rectangle {
                id: brightColorSettingArea
                anchors.left: parent.left
                y: darkColorSettingArea.y + darkColorSettingArea.height + regularFontSizeSetting.sliderBody.value
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: darkColorSettingInput.textInput.text
                Text {
                    id: brightColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("样式主色")
                    color: textColorSettingInput.textInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                TextInputItem {
                    id: brightColorSettingInput
                    textInputItemRadius: elementRadiusSetting.sliderBody.value
                    textInputItemFocusBorderColor: brightColorSettingInput.textInput.text
                    textInputItemDefaultBorderColor: darkColorSettingInput.textInput.text
                    textInputItemBackgroundColor: mediumColorSettingInput.textInput.text
                    textInputItemText: themeConfig.value("brightColor", themeConfig.brightColor)
                    textInputItemTextColor: lightColorSettingInput.textInput.text
                    textInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    textInputItemPlaceholderText: qsTr("#xxxxxx")
                    textInputItemPlaceholderColor: textColorSettingInput.textInput.text
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                }
            }
            Rectangle {
                id: textColorSettingArea
                anchors.right: parent.right
                y: mediumColorSettingArea.y + mediumColorSettingArea.height + regularFontSizeSetting.sliderBody.value
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: darkColorSettingInput.textInput.text
                Text {
                    id: textColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("文本主色")
                    color: textColorSettingInput.textInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                TextInputItem {
                    id: textColorSettingInput
                    textInputItemRadius: elementRadiusSetting.sliderBody.value
                    textInputItemFocusBorderColor: brightColorSettingInput.textInput.text
                    textInputItemDefaultBorderColor: darkColorSettingInput.textInput.text
                    textInputItemBackgroundColor: mediumColorSettingInput.textInput.text
                    textInputItemText: themeConfig.value("textColor", themeConfig.textColor)
                    textInputItemTextColor: lightColorSettingInput.textInput.text
                    textInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    textInputItemPlaceholderText: qsTr("#xxxxxx")
                    textInputItemPlaceholderColor: textColorSettingInput.textInput.text
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                }
            }
            Rectangle {
                id: lightColorSettingArea
                anchors.left: parent.left
                y: brightColorSettingArea.y + brightColorSettingArea.height + regularFontSizeSetting.sliderBody.value
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: darkColorSettingInput.textInput.text
                Text {
                    id: lightColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("文本亮色")
                    color: textColorSettingInput.textInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                TextInputItem {
                    id: lightColorSettingInput
                    textInputItemRadius: elementRadiusSetting.sliderBody.value
                    textInputItemFocusBorderColor: brightColorSettingInput.textInput.text
                    textInputItemDefaultBorderColor: darkColorSettingInput.textInput.text
                    textInputItemBackgroundColor: mediumColorSettingInput.textInput.text
                    textInputItemText: themeConfig.value("lightColor", themeConfig.lightColor)
                    textInputItemTextColor: lightColorSettingInput.textInput.text
                    textInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    textInputItemPlaceholderText: qsTr("#xxxxxx")
                    textInputItemPlaceholderColor: textColorSettingInput.textInput.text
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                }
            }
            Rectangle {
                id: shadowColorSettingArea
                anchors.right: parent.right
                y: textColorSettingArea.y + textColorSettingArea.height + regularFontSizeSetting.sliderBody.value
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: darkColorSettingInput.textInput.text
                Text {
                    id: shadowColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("阴影主色")
                    color: textColorSettingInput.textInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                TextInputItem {
                    id: shadowColorSettingInput
                    textInputItemRadius: elementRadiusSetting.sliderBody.value
                    textInputItemFocusBorderColor: brightColorSettingInput.textInput.text
                    textInputItemDefaultBorderColor: darkColorSettingInput.textInput.text
                    textInputItemBackgroundColor: mediumColorSettingInput.textInput.text
                    textInputItemText: themeConfig.value("shadowColor", themeConfig.shadowColor)
                    textInputItemTextColor: lightColorSettingInput.textInput.text
                    textInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    textInputItemPlaceholderText: qsTr("#xxxxxx")
                    textInputItemPlaceholderColor: textColorSettingInput.textInput.text
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                }
            }
        }
        ButtonItem {
            id: settingButton
            buttonItemRadius: elementRadiusSetting.sliderBody.value
            buttonItemBackgroundColor: brightColorSettingInput.textInput.text
            buttonItemAnimationTime: animationTimeSetting.sliderBody.value
            buttonItemLabelText: qsTr("保存设置")
            buttonItemLabelColor: lightColorSettingInput.textInput.text
            buttonItemLabelSize: {
                return Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 5);
            }
            function buttonItemClick() {
                themeConfig.setValue("windowRadius", windowRadiusSetting.sliderBody.value);
                themeConfig.setValue("elementRedius", elementRadiusSetting.sliderBody.value);
                themeConfig.setValue("regularFontSize", regularFontSizeSetting.sliderBody.value);
                themeConfig.setValue("animationTime", animationTimeSetting.sliderBody.value);
                themeConfig.setValue("darkColor", darkColorSettingInput.textInput.text);
                themeConfig.setValue("mediumColor", mediumColorSettingInput.textInput.text);
                themeConfig.setValue("brightColor", brightColorSettingInput.textInput.text);
                themeConfig.setValue("lightColor", lightColorSettingInput.textInput.text);
                themeConfig.setValue("textColor", textColorSettingInput.textInput.text);
                themeConfig.setValue("shadowColor", shadowColorSettingInput.textInput.text);
                themeConfig.sync();
            }
            x: regularFontSizeSetting.sliderBody.value * 2
            y: colorSettingArea.y + colorSettingArea.height + regularFontSizeSetting.sliderBody.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value / 2 * 5
        }
    }

    Rectangle {
        id: qrCodeLoginArea
        visible: false
        anchors {
            left: rootBack.left
            right: rootBack.right
        }
        y: rootBack.height / 3
        height: parent.height - y - rootBack.anchors.margins
        bottomLeftRadius: windowRadiusSetting.sliderBody.value
        bottomRightRadius: windowRadiusSetting.sliderBody.value
        color: darkColorSettingInput.textInput.text
        LinkItem {
            id: qrCodeLoginLeftLink
            x: regularFontSizeSetting.sliderBody.value * 2
            y: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width / 2 - x
            height: regularFontSizeSetting.sliderBody.value
            labelText: qsTr("账密登录")
            labelColor: brightColorSettingInput.textInput.text
            labelSize: regularFontSizeSetting.sliderBody.value
            animationTime: animationTimeSetting.sliderBody.value
            function linkItemClick() {
                loginArea.visible = true;
                settingArea.visible = false;
                qrCodeLoginArea.visible = false;
                signArea.visible = false;
            }
        }
        LinkItem {
            id: qrCodeLoginRightLink
            x: parent.width / 2
            y: regularFontSizeSetting.sliderBody.value * 2
            width: signLeftLink.width
            height: regularFontSizeSetting.sliderBody.value
            labelText: qsTr("注册账户")
            labelColor: brightColorSettingInput.textInput.text
            labelSize: regularFontSizeSetting.sliderBody.value
            animationTime: animationTimeSetting.sliderBody.value
            function linkItemClick() {
                signArea.visible = true;
                loginArea.visible = false;
                settingArea.visible = false;
                qrCodeLoginArea.visible = false;
            }
        }
    }

    Rectangle {
        id: signArea
        visible: false
        anchors {
            left: rootBack.left
            right: rootBack.right
        }
        y: rootBack.height / 3
        height: parent.height - y - rootBack.anchors.margins
        bottomLeftRadius: windowRadiusSetting.sliderBody.value
        bottomRightRadius: windowRadiusSetting.sliderBody.value
        color: darkColorSettingInput.textInput.text
        LinkItem {
            id: signLeftLink
            x: regularFontSizeSetting.sliderBody.value * 2
            y: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width / 2 - x
            height: regularFontSizeSetting.sliderBody.value
            labelText: qsTr("账密登录")
            labelColor: brightColorSettingInput.textInput.text
            labelSize: regularFontSizeSetting.sliderBody.value
            animationTime: animationTimeSetting.sliderBody.value
            function linkItemClick() {
                loginArea.visible = true;
                settingArea.visible = false;
                qrCodeLoginArea.visible = false;
                signArea.visible = false;
            }
        }
        LinkItem {
            id: signRightLink
            x: parent.width / 2
            y: regularFontSizeSetting.sliderBody.value * 2
            width: signLeftLink.width
            height: regularFontSizeSetting.sliderBody.value
            labelText: qsTr("扫码登录")
            labelColor: brightColorSettingInput.textInput.text
            labelSize: regularFontSizeSetting.sliderBody.value
            animationTime: animationTimeSetting.sliderBody.value
            function linkItemClick() {
                qrCodeLoginArea.visible = true;
                loginArea.visible = false;
                settingArea.visible = false;
                signArea.visible = false;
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
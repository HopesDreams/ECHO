import QtQml
import QtCore
import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import com.tcpclient

import "qrc:/"

Window {
    id: root

    property string configDirName: "/config"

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
        radius: 12
        samples: regularFontSizeSetting.sliderBody.value
        color: shadowColorSettingInput.colorInput.text
        source: rootBack
    }

    Rectangle {
        id: rootBack
        anchors {
            fill: parent
            margins: regularFontSizeSetting.sliderBody.value / 2
        }
        radius: windowRadiusSetting.sliderBody.value
        color: backColorSettingInput.colorInput.text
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
            color: backColorSettingInput.colorInput.text
            ColorAnimation {
                id: settingParallelAnimation
                target: setting
                property: "color"
                to: brightColorSettingInput.colorInput.text
                duration: animationTimeSetting.sliderBody.value
            }
            ColorAnimation {
                id: settingParallelAnimationReverse
                target: setting
                property: "color"
                to: backColorSettingInput.colorInput.text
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
                color: textColorSettingInput.colorInput.text
                font.bold: true
                font.family: themeConfig.value("nerdFont", themeConfig.nerdFont)
                font.pixelSize: Math.floor(windowRadiusSetting.sliderBody.value / 3 > regularFontSizeSetting.sliderBody.value * 2 ? windowRadiusSetting.sliderBody.value / 3 : regularFontSizeSetting.sliderBody.value * 2)
                ColorAnimation {
                    id: settingLabelParallelAnimation
                    target: settingLabel
                    property: "color"
                    to: lightColorSettingInput.colorInput.text
                    duration: animationTimeSetting.sliderBody.value
                }
                ColorAnimation {
                    id: settingLabelParallelAnimationReverse
                    target: settingLabel
                    property: "color"
                    to: textColorSettingInput.colorInput.text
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
            color: backColorSettingInput.colorInput.text
            ColorAnimation {
                id: exitParallelAnimation
                target: exit
                property: "color"
                to: brightColorSettingInput.colorInput.text
                duration: animationTimeSetting.sliderBody.value
            }
            ColorAnimation {
                id: exitParallelAnimationReverse
                target: exit
                property: "color"
                to: backColorSettingInput.colorInput.text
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
                color: textColorSettingInput.colorInput.text
                font.bold: true
                font.pixelSize: Math.floor(windowRadiusSetting.sliderBody.value / 2 > regularFontSizeSetting.sliderBody.value * 2 ? windowRadiusSetting.sliderBody.value / 2 : regularFontSizeSetting.sliderBody.value * 2)
                ColorAnimation {
                    id: exitLabelParallelAnimation
                    target: exitLabel
                    property: "color"
                    to: lightColorSettingInput.colorInput.text
                    duration: animationTimeSetting.sliderBody.value
                }
                ColorAnimation {
                    id: exitLabelParallelAnimationReverse
                    target: exitLabel
                    property: "color"
                    to: textColorSettingInput.colorInput.text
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
        color: backColorSettingInput.colorInput.text
        TextInputItem {
            id: srcInput
            textInputItemRadius: elementRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
            textInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
            textInputItemBackgroundColor: foreColorSettingInput.colorInput.text
            textInputItemTextColor: lightColorSettingInput.colorInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入服务地址")
            textInputItemPlaceholderColor: textColorSettingInput.colorInput.text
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
            color: backColorSettingInput.colorInput.text
            ButtonItem {
                id: srcTestButton
                buttonItemRadius: elementRadiusSetting.sliderBody.value
                buttonItemBackgroundColor: brightColorSettingInput.colorInput.text
                buttonItemAnimationTime: animationTimeSetting.sliderBody.value
                buttonItemLabelText: qsTr("测试连接")
                buttonItemLabelColor: lightColorSettingInput.colorInput.text
                buttonItemLabelSize: Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 3)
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
                color: lightColorSettingInput.colorInput.text
                font.pixelSize: Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 3)
                verticalAlignment: Text.AlignVCenter
            }
        }
        TextInputItem {
            id: loginUserInput
            textInputItemRadius: elementRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
            textInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
            textInputItemBackgroundColor: foreColorSettingInput.colorInput.text
            textInputItemTextColor: lightColorSettingInput.colorInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入账户")
            textInputItemPlaceholderColor: textColorSettingInput.colorInput.text
            x: regularFontSizeSetting.sliderBody.value * 2
            y: srcTestArea.y + srcTestArea.height + regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        TextInputItem {
            id: loginPasswordInput
            textInputItemRadius: elementRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
            textInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
            textInputItemBackgroundColor: foreColorSettingInput.colorInput.text
            textInputItemTextColor: lightColorSettingInput.colorInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入密码")
            textInputItemPlaceholderColor: textColorSettingInput.colorInput.text
            x: regularFontSizeSetting.sliderBody.value * 2
            y: loginUserInput.y + loginUserInput.height + regularFontSizeSetting.sliderBody.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        ButtonItem {
            id: loginButton
            buttonItemRadius: elementRadiusSetting.sliderBody.value
            buttonItemBackgroundColor: brightColorSettingInput.colorInput.text
            buttonItemAnimationTime: animationTimeSetting.sliderBody.value
            buttonItemLabelText: qsTr("登录")
            buttonItemLabelColor: lightColorSettingInput.colorInput.text
            buttonItemLabelSize: Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 5)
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
            labelColor: brightColorSettingInput.colorInput.text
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
            labelColor: brightColorSettingInput.colorInput.text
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
        color: backColorSettingInput.colorInput.text
        SliderItem {
            id: windowRadiusSetting
            sliderItemRadius: elementRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: backColorSettingInput.colorInput.text
            sliderItemTo: 56
            sliderItemValue: themeConfig.value("windowRadius", themeConfig.windowRadius)
            sliderItemStepSize: 1
            sliderItemColor: foreColorSettingInput.colorInput.text
            sliderItemHandleColor: textColorSettingInput.colorInput.text
            sliderItemLabelText: qsTr("窗口圆角尺寸")
            sliderItemLabelColor: textColorSettingInput.colorInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            x: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: elementRadiusSetting
            sliderItemRadius: elementRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: backColorSettingInput.colorInput.text
            sliderItemTo: windowRadiusSetting.sliderBody.value / 2
            sliderItemValue: themeConfig.value("elementRedius", themeConfig.elementRedius)
            sliderItemStepSize: 1
            sliderItemColor: foreColorSettingInput.colorInput.text
            sliderItemHandleColor: textColorSettingInput.colorInput.text
            sliderItemLabelText: qsTr("元素圆角尺寸")
            sliderItemLabelColor: textColorSettingInput.colorInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            x: regularFontSizeSetting.sliderBody.value * 2
            y: windowRadiusSetting.y + windowRadiusSetting.height + regularFontSizeSetting.sliderBody.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: regularFontSizeSetting
            sliderItemRadius: elementRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: backColorSettingInput.colorInput.text
            sliderItemFrom: 8
            sliderItemTo: 24
            sliderItemValue: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
            sliderItemStepSize: 1
            sliderItemColor: foreColorSettingInput.colorInput.text
            sliderItemHandleColor: textColorSettingInput.colorInput.text
            sliderItemLabelText: qsTr("基准字体大小")
            sliderItemLabelColor: textColorSettingInput.colorInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            x: regularFontSizeSetting.sliderBody.value * 2
            y: elementRadiusSetting.y + elementRadiusSetting.height + regularFontSizeSetting.sliderBody.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: animationTimeSetting
            sliderItemRadius: elementRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: backColorSettingInput.colorInput.text
            sliderItemFrom: 0
            sliderItemTo: 3000
            sliderItemValue: themeConfig.value("animationTime", themeConfig.animationTime)
            sliderItemStepSize: 50
            sliderItemColor: foreColorSettingInput.colorInput.text
            sliderItemHandleColor: textColorSettingInput.colorInput.text
            sliderItemLabelText: qsTr("动画过渡时间")
            sliderItemLabelColor: textColorSettingInput.colorInput.text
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
            color: backColorSettingInput.colorInput.text
            Rectangle {
                id: backColorSettingArea
                anchors {
                    top: parent.top
                    left: parent.left
                }
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: backColorSettingInput.colorInput.text
                Text {
                    id: backColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("背景色")
                    color: textColorSettingInput.colorInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                ColorInputItem {
                    id: backColorSettingInput
                    colorInputItemRadius: elementRadiusSetting.sliderBody.value
                    colorInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
                    colorInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
                    colorInputItemBackgroundColor: foreColorSettingInput.colorInput.text
                    colorInputItemText: themeConfig.value("backColor", themeConfig.backColor)
                    colorInputItemTextColor: lightColorSettingInput.colorInput.text
                    colorInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    colorInputItemPlaceholderText: qsTr("#xxxxxx")
                    colorInputItemPlaceholderColor: textColorSettingInput.colorInput.text
                    anchors {
                        top: parent.top
                        right: parent.right
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                }
            }
            Rectangle {
                id: foreColorSettingArea
                anchors {
                    top: parent.top
                    right: parent.right
                }
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: backColorSettingInput.colorInput.text
                Text {
                    id: foreColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("前景色")
                    color: textColorSettingInput.colorInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                ColorInputItem {
                    id: foreColorSettingInput
                    colorInputItemRadius: elementRadiusSetting.sliderBody.value
                    colorInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
                    colorInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
                    colorInputItemBackgroundColor: foreColorSettingInput.colorInput.text
                    colorInputItemText: themeConfig.value("foreColor", themeConfig.foreColor)
                    colorInputItemTextColor: lightColorSettingInput.colorInput.text
                    colorInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    colorInputItemPlaceholderText: qsTr("#xxxxxx")
                    colorInputItemPlaceholderColor: textColorSettingInput.colorInput.text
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
                y: backColorSettingArea.y + backColorSettingArea.height + regularFontSizeSetting.sliderBody.value
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: backColorSettingInput.colorInput.text
                Text {
                    id: brightColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("主题色")
                    color: textColorSettingInput.colorInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                ColorInputItem {
                    id: brightColorSettingInput
                    colorInputItemRadius: elementRadiusSetting.sliderBody.value
                    colorInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
                    colorInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
                    colorInputItemBackgroundColor: foreColorSettingInput.colorInput.text
                    colorInputItemText: themeConfig.value("brightColor", themeConfig.brightColor)
                    colorInputItemTextColor: lightColorSettingInput.colorInput.text
                    colorInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    colorInputItemPlaceholderText: qsTr("#xxxxxx")
                    colorInputItemPlaceholderColor: textColorSettingInput.colorInput.text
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
                y: foreColorSettingArea.y + foreColorSettingArea.height + regularFontSizeSetting.sliderBody.value
                width: parent.width / 2
                height: regularFontSizeSetting.sliderBody.value * 2
                color: backColorSettingInput.colorInput.text
                Text {
                    id: textColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("文本色")
                    color: textColorSettingInput.colorInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                ColorInputItem {
                    id: textColorSettingInput
                    colorInputItemRadius: elementRadiusSetting.sliderBody.value
                    colorInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
                    colorInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
                    colorInputItemBackgroundColor: foreColorSettingInput.colorInput.text
                    colorInputItemText: themeConfig.value("textColor", themeConfig.textColor)
                    colorInputItemTextColor: lightColorSettingInput.colorInput.text
                    colorInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    colorInputItemPlaceholderText: qsTr("#xxxxxx")
                    colorInputItemPlaceholderColor: textColorSettingInput.colorInput.text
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
                color: backColorSettingInput.colorInput.text
                Text {
                    id: lightColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("高亮色")
                    color: textColorSettingInput.colorInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                ColorInputItem {
                    id: lightColorSettingInput
                    colorInputItemRadius: elementRadiusSetting.sliderBody.value
                    colorInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
                    colorInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
                    colorInputItemBackgroundColor: foreColorSettingInput.colorInput.text
                    colorInputItemText: themeConfig.value("lightColor", themeConfig.lightColor)
                    colorInputItemTextColor: lightColorSettingInput.colorInput.text
                    colorInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    colorInputItemPlaceholderText: qsTr("#xxxxxx")
                    colorInputItemPlaceholderColor: textColorSettingInput.colorInput.text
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
                color: backColorSettingInput.colorInput.text
                Text {
                    id: shadowColorSettingLabel
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: parent.width / 2
                    text: qsTr("阴影色")
                    color: textColorSettingInput.colorInput.text
                    font.pixelSize: regularFontSizeSetting.sliderBody.value
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                ColorInputItem {
                    id: shadowColorSettingInput
                    colorInputItemRadius: elementRadiusSetting.sliderBody.value
                    colorInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
                    colorInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
                    colorInputItemBackgroundColor: foreColorSettingInput.colorInput.text
                    colorInputItemText: themeConfig.value("shadowColor", themeConfig.shadowColor)
                    colorInputItemTextColor: lightColorSettingInput.colorInput.text
                    colorInputItemTextSize: regularFontSizeSetting.sliderBody.value
                    colorInputItemPlaceholderText: qsTr("#xxxxxx")
                    colorInputItemPlaceholderColor: textColorSettingInput.colorInput.text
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
            buttonItemBackgroundColor: brightColorSettingInput.colorInput.text
            buttonItemAnimationTime: animationTimeSetting.sliderBody.value
            buttonItemLabelText: qsTr("保存设置")
            buttonItemLabelColor: lightColorSettingInput.colorInput.text
            buttonItemLabelSize: {
                return Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 5);
            }
            function buttonItemClick() {
                themeConfig.setValue("windowRadius", windowRadiusSetting.sliderBody.value);
                themeConfig.setValue("elementRedius", elementRadiusSetting.sliderBody.value);
                themeConfig.setValue("regularFontSize", regularFontSizeSetting.sliderBody.value);
                themeConfig.setValue("animationTime", animationTimeSetting.sliderBody.value);
                themeConfig.setValue("backColor", backColorSettingInput.colorInput.text);
                themeConfig.setValue("foreColor", foreColorSettingInput.colorInput.text);
                themeConfig.setValue("brightColor", brightColorSettingInput.colorInput.text);
                themeConfig.setValue("lightColor", lightColorSettingInput.colorInput.text);
                themeConfig.setValue("textColor", textColorSettingInput.colorInput.text);
                themeConfig.setValue("shadowColor", shadowColorSettingInput.colorInput.text);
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
        color: backColorSettingInput.colorInput.text
        LinkItem {
            id: qrCodeLoginLeftLink
            x: regularFontSizeSetting.sliderBody.value * 2
            y: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width / 2 - x
            height: regularFontSizeSetting.sliderBody.value
            labelText: qsTr("账密登录")
            labelColor: brightColorSettingInput.colorInput.text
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
            labelColor: brightColorSettingInput.colorInput.text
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
        color: backColorSettingInput.colorInput.text
        LinkItem {
            id: signLeftLink
            x: regularFontSizeSetting.sliderBody.value * 2
            y: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width / 2 - x
            height: regularFontSizeSetting.sliderBody.value
            labelText: qsTr("账密登录")
            labelColor: brightColorSettingInput.colorInput.text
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
            labelColor: brightColorSettingInput.colorInput.text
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
        if (themeConfig.value("backColor", "NULL") === "NULL") {
            themeConfig.setValue("backColor", themeConfig.backColor);
            res = true;
        }
        if (themeConfig.value("foreColor", "NULL") === "NULL") {
            themeConfig.setValue("foreColor", themeConfig.foreColor);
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
        location: "file:///" + appDirPath.replace(/\\/g, "/") + root.configDirName + "/themeProfile.conf"
        property int windowRadius: 24
        property int elementRedius: 8
        property int regularFontSize: 16
        property int animationTime: 100
        property string backColor: "#222831"
        property string foreColor: "#393e46"
        property string brightColor: "#00adb5"
        property string lightColor: "#cbedde"
        property string textColor: "#687286"
        property string shadowColor: "#161821"
        property string nerdFont: "0xProto Nerd Font"
    }
}
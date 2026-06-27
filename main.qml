import QtQml
import QtCore
import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import com.tcpsocket
import com.sha256
import "qrc:/components"
import "qrc:/dialogWindowItem"

Window {
    id: root
    width: regularFontSizeSetting.sliderBody.value * 24
    height: regularFontSizeSetting.sliderBody.value * 32
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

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
            width: settingLabel.font.pixelSize * 3
            height: settingLabel.font.pixelSize * 2
            radius: componentRadiusSetting.sliderBody.value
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
                font.pixelSize: regularFontSizeSetting.sliderBody.value * 3 / 2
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
            width: exitLabel.font.pixelSize * 3
            height: exitLabel.font.pixelSize * 2
            radius: componentRadiusSetting.sliderBody.value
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
                font.pixelSize: regularFontSizeSetting.sliderBody.value * 3 / 2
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
                onClicked: Qt.quit()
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
            id: loginSrcInput
            textInputItemRadius: componentRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
            textInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
            textInputItemBackgroundColor: foreColorSettingInput.colorInput.text
            textInputItemTextColor: lightColorSettingInput.colorInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入服务地址")
            textInputItemPlaceholderColor: textColorSettingInput.colorInput.text
            textInput.validator: RegularExpressionValidator {
                regularExpression: /(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/
            }
            x: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        TextInputItem {
            id: loginUserInput
            textInputItemRadius: componentRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
            textInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
            textInputItemBackgroundColor: foreColorSettingInput.colorInput.text
            textInputItemTextColor: lightColorSettingInput.colorInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入账户")
            textInputItemPlaceholderColor: textColorSettingInput.colorInput.text
            textInput.text: userInformation.value("uid", "")
            x: regularFontSizeSetting.sliderBody.value * 2
            y: loginSrcInput.y + loginSrcInput.height + regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        TextInputItem {
            id: loginPasswordInput
            textInputItemRadius: componentRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
            textInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
            textInputItemBackgroundColor: foreColorSettingInput.colorInput.text
            textInputItemTextColor: lightColorSettingInput.colorInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入密码")
            textInputItemPlaceholderColor: textColorSettingInput.colorInput.text
            textInput.echoMode: TextInput.Password
            textInput.maximumLength: 16
            x: regularFontSizeSetting.sliderBody.value * 2
            y: loginUserInput.y + loginUserInput.height + regularFontSizeSetting.sliderBody.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        ButtonItem {
            id: loginButton
            buttonItemRadius: componentRadiusSetting.sliderBody.value
            buttonItemBackgroundColor: brightColorSettingInput.colorInput.text
            buttonItemAnimationTime: animationTimeSetting.sliderBody.value
            buttonItemLabelText: qsTr("登录")
            buttonItemLabelColor: lightColorSettingInput.colorInput.text
            buttonItemLabelSize: Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 5)
            function buttonItemClick() {
                let alterObject = Qt.createComponent("/components/Alter.qml").createObject(root, {
                    alterLabelSize: regularFontSizeSetting.sliderBody.value,
                    alterRadius: componentRadiusSetting.sliderBody.value,
                    alterBackgroundColor: foreColorSettingInput.colorInput.text,
                    alterAnimationTime: animationTimeSetting.sliderBody.value,
                    alterPauseTime: alterPauseTimeSetting.sliderBody.value,
                    alterLabelColor: lightColorSettingInput.colorInput.text
                });
                if (loginSrcInput.textInput.length === 0) {
                    loginSrcInput.textInput.focus = true;
                    alterObject.alterLabelText = "请输入服务地址";
                } else if (!new RegExp(/(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/).test(loginSrcInput.textInput.text)) {
                    loginSrcInput.textInput.focus = true;
                    alterObject.alterLabelText = "服务地址格式异常";
                } else if (loginUserInput.textInput.length === 0) {
                    loginUserInput.textInput.focus = true;
                    alterObject.alterLabelText = "请输入账户";
                } else if (loginPasswordInput.textInput.length === 0) {
                    loginPasswordInput.textInput.focus = true;
                    alterObject.alterLabelText = "请输入密码";
                } else {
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
            sliderItemRadius: componentRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: backColorSettingInput.colorInput.text
            sliderItemTo: regularFontSizeSetting.sliderBody.value * 2
            sliderItemValue: themeConfig.value("windowRadius", themeConfig.windowRadius)
            sliderItemStepSize: 1
            sliderItemColor: foreColorSettingInput.colorInput.text
            sliderItemHandleColor: textColorSettingInput.colorInput.text
            sliderItemLabelText: qsTr("窗口圆角尺寸")
            sliderItemLabelColor: textColorSettingInput.colorInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            sliderItemValueUnit: qsTr("像素")
            x: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: componentRadiusSetting
            sliderItemRadius: componentRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: backColorSettingInput.colorInput.text
            sliderItemTo: regularFontSizeSetting.sliderBody.value * 2
            sliderItemValue: themeConfig.value("componentRadius", themeConfig.componentRadius)
            sliderItemStepSize: 1
            sliderItemColor: foreColorSettingInput.colorInput.text
            sliderItemHandleColor: textColorSettingInput.colorInput.text
            sliderItemLabelText: qsTr("元素圆角尺寸")
            sliderItemLabelColor: textColorSettingInput.colorInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            sliderItemValueUnit: qsTr("像素")
            x: regularFontSizeSetting.sliderBody.value * 2
            y: windowRadiusSetting.y + windowRadiusSetting.height + regularFontSizeSetting.sliderBody.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: regularFontSizeSetting
            sliderItemRadius: componentRadiusSetting.sliderBody.value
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
            sliderItemValueUnit: qsTr("像素")
            x: regularFontSizeSetting.sliderBody.value * 2
            y: componentRadiusSetting.y + componentRadiusSetting.height + regularFontSizeSetting.sliderBody.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: animationTimeSetting
            sliderItemRadius: componentRadiusSetting.sliderBody.value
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
            sliderItemValueUnit: qsTr("毫秒")
            x: regularFontSizeSetting.sliderBody.value * 2
            y: regularFontSizeSetting.y + regularFontSizeSetting.height + regularFontSizeSetting.sliderBody.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        SliderItem {
            id: alterPauseTimeSetting
            sliderItemRadius: componentRadiusSetting.sliderBody.value
            sliderItemBackgroundColor: backColorSettingInput.colorInput.text
            sliderItemFrom: 50
            sliderItemTo: 500
            sliderItemValue: themeConfig.value("alterPauseTime", themeConfig.alterPauseTime)
            sliderItemStepSize: 50
            sliderItemColor: foreColorSettingInput.colorInput.text
            sliderItemHandleColor: textColorSettingInput.colorInput.text
            sliderItemLabelText: qsTr("弹窗滞留时间")
            sliderItemLabelColor: textColorSettingInput.colorInput.text
            sliderItemLabelSize: regularFontSizeSetting.sliderBody.value
            sliderItemValueUnit: qsTr("毫秒/字")
            x: regularFontSizeSetting.sliderBody.value * 2
            y: animationTimeSetting.y + animationTimeSetting.height + regularFontSizeSetting.sliderBody.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        Rectangle {
            id: colorSettingArea
            x: regularFontSizeSetting.sliderBody.value * 2
            y: alterPauseTimeSetting.y + alterPauseTimeSetting.height + regularFontSizeSetting.sliderBody.value;
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 7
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
                    colorInputItemRadius: componentRadiusSetting.sliderBody.value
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
                    colorInputItemRadius: componentRadiusSetting.sliderBody.value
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
                y: backColorSettingArea.y + backColorSettingArea.height + regularFontSizeSetting.sliderBody.value / 2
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
                    colorInputItemRadius: componentRadiusSetting.sliderBody.value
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
                y: foreColorSettingArea.y + foreColorSettingArea.height + regularFontSizeSetting.sliderBody.value / 2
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
                    colorInputItemRadius: componentRadiusSetting.sliderBody.value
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
                y: brightColorSettingArea.y + brightColorSettingArea.height + regularFontSizeSetting.sliderBody.value / 2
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
                    colorInputItemRadius: componentRadiusSetting.sliderBody.value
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
                y: textColorSettingArea.y + textColorSettingArea.height + regularFontSizeSetting.sliderBody.value / 2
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
                    colorInputItemRadius: componentRadiusSetting.sliderBody.value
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
            buttonItemRadius: componentRadiusSetting.sliderBody.value
            buttonItemBackgroundColor: brightColorSettingInput.colorInput.text
            buttonItemAnimationTime: animationTimeSetting.sliderBody.value
            buttonItemLabelText: qsTr("保存设置")
            buttonItemLabelColor: lightColorSettingInput.colorInput.text
            buttonItemLabelSize: {
                return Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 5);
            }
            function buttonItemClick() {
                themeConfig.setValue("windowRadius", windowRadiusSetting.sliderBody.value);
                themeConfig.setValue("componentRadius", componentRadiusSetting.sliderBody.value);
                themeConfig.setValue("regularFontSize", regularFontSizeSetting.sliderBody.value);
                themeConfig.setValue("animationTime", animationTimeSetting.sliderBody.value);
                themeConfig.setValue("alterPauseTime", alterPauseTimeSetting.sliderBody.value);
                themeConfig.setValue("backColor", backColorSettingInput.colorInput.text);
                themeConfig.setValue("foreColor", foreColorSettingInput.colorInput.text);
                themeConfig.setValue("brightColor", brightColorSettingInput.colorInput.text);
                themeConfig.setValue("lightColor", lightColorSettingInput.colorInput.text);
                themeConfig.setValue("textColor", textColorSettingInput.colorInput.text);
                themeConfig.setValue("shadowColor", shadowColorSettingInput.colorInput.text);
                themeConfig.sync();
                Qt.createComponent("/components/Alter.qml").createObject(root, {
                    alterLabelText: qsTr("设置已保存"),
                    alterLabelSize: regularFontSizeSetting.sliderBody.value,
                    alterRadius: componentRadiusSetting.sliderBody.value,
                    alterBackgroundColor: foreColorSettingInput.colorInput.text,
                    alterAnimationTime: animationTimeSetting.sliderBody.value,
                    alterPauseTime: alterPauseTimeSetting.sliderBody.value,
                    alterLabelColor: lightColorSettingInput.colorInput.text
                });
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
        TcpSocket {
            id: signTcpSocket
            onConnected: {
                sendMessage('0', "Connect test message.");
            }
            onDisconnected: {
                Qt.createComponent("/components/Alter.qml").createObject(root, {
                    alterLabelText: qsTr("链接断开"),
                    alterLabelSize: regularFontSizeSetting.sliderBody.value,
                    alterRadius: componentRadiusSetting.sliderBody.value,
                    alterBackgroundColor: foreColorSettingInput.colorInput.text,
                    alterAnimationTime: animationTimeSetting.sliderBody.value,
                    alterPauseTime: alterPauseTimeSetting.sliderBody.value,
                    alterLabelColor: lightColorSettingInput.colorInput.text
                });
            }
            onMessageReceived: (message)=> {
                switch (message[1]) {
                // 0：测试连接；
                // 1：判断是否需要邮箱验证
                // 2：注册请求（密码经 [x = (SHA256 y) xor y] 加密）
                // 3：请求验证码
                // 4：确认验证码
                    case '0':
                        Qt.createComponent("/components/Alter.qml").createObject(root, {
                            alterLabelText: qsTr("连接成功"),
                            alterLabelSize: regularFontSizeSetting.sliderBody.value,
                            alterRadius: componentRadiusSetting.sliderBody.value,
                            alterBackgroundColor: foreColorSettingInput.colorInput.text,
                            alterAnimationTime: animationTimeSetting.sliderBody.value,
                            alterPauseTime: alterPauseTimeSetting.sliderBody.value,
                            alterLabelColor: lightColorSettingInput.colorInput.text
                        });
                        sendMessage('1', "Email verify.");
                        break;
                    case '1':
                        if (message.substr(4) === "true") {
                            signArea.enabled = false;
                            let emailVerifyDialogWindowItem = Qt.createComponent("/dialogWindowItem/emailVerifyDialogWindowItem.qml").createObject(null);
                            emailVerifyDialogWindowItem.sendEmail.connect(function() {
                                emailVerifyDialogWindowItem.verifyCodeButton.visible = false;
                                sendMessage('3', emailVerifyDialogWindowItem.emailTextInput.textInput.text);
                            });
                            emailVerifyDialogWindowItem.verifyEmail.connect(function() {
                                sendMessage('4', emailVerifyDialogWindowItem.verifyCodeInput.textInput.text);
                                emailVerifyDialogWindowItem.destroy();
                            });
                            emailVerifyDialogWindowItem.closeVerify.connect(function() {
                                disconnectFromHost();
                                signArea.enabled = true;
                            });
                        } else if (message.substr(4) === "false") {
                            sendMessage('2', sha256.stringXor(sha256.getSHA256(signPasswordInput.textInput.text), signPasswordInput.textInput.text));
                        }
                        break;
                    case '2':
                        Qt.createComponent("/components/Alter.qml").createObject(root, {
                            alterLabelText: qsTr("注册成功，请妥善保存 UID"),
                            alterLabelSize: regularFontSizeSetting.sliderBody.value,
                            alterRadius: componentRadiusSetting.sliderBody.value,
                            alterBackgroundColor: foreColorSettingInput.colorInput.text,
                            alterAnimationTime: animationTimeSetting.sliderBody.value,
                            alterPauseTime: alterPauseTimeSetting.sliderBody.value,
                            alterLabelColor: lightColorSettingInput.colorInput.text
                        });
                        userInformation.setValue("uid", message.substr(4));
                        userInformation.sync();
                        loginArea.visible = true;
                        settingArea.visible = false;
                        qrCodeLoginArea.visible = false;
                        signArea.visible = false;
                        loginSrcInput.textInput.text = signSrcInput.textInput.text;
                        loginUserInput.textInput.text = userInformation.value("uid");
                        loginPasswordInput.textInput.text = signPasswordInput.textInput.text;
                        break;
                    default:
                        break;
                }
            }
            onErrorOccurred: (error)=> {
                Qt.createComponent("/components/Alter.qml").createObject(root, {
                    alterLabelText: qsTr("链接异常"),
                    alterLabelSize: regularFontSizeSetting.sliderBody.value,
                    alterRadius: componentRadiusSetting.sliderBody.value,
                    alterBackgroundColor: foreColorSettingInput.colorInput.text,
                    alterAnimationTime: animationTimeSetting.sliderBody.value,
                    alterPauseTime: alterPauseTimeSetting.sliderBody.value,
                    alterLabelColor: lightColorSettingInput.colorInput.text
                });
            }
        }
        TextInputItem {
            id: signSrcInput
            textInputItemRadius: componentRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
            textInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
            textInputItemBackgroundColor: foreColorSettingInput.colorInput.text
            textInputItemTextColor: lightColorSettingInput.colorInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入服务地址")
            textInputItemPlaceholderColor: textColorSettingInput.colorInput.text
            textInput.validator: RegularExpressionValidator {
                regularExpression: /(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/
            }
            x: regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        TextInputItem {
            id: signPasswordInput
            textInputItemRadius: componentRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
            textInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
            textInputItemBackgroundColor: foreColorSettingInput.colorInput.text
            textInputItemTextColor: lightColorSettingInput.colorInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此键入密码")
            textInputItemPlaceholderColor: textColorSettingInput.colorInput.text
            textInput.echoMode: TextInput.Password
            textInput.maximumLength: 16
            x: regularFontSizeSetting.sliderBody.value * 2
            y: signSrcInput.y + signSrcInput.height + regularFontSizeSetting.sliderBody.value * 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        TextInputItem {
            id: signPasswordInputRepeat
            textInputItemRadius: componentRadiusSetting.sliderBody.value
            textInputItemFocusBorderColor: brightColorSettingInput.colorInput.text
            textInputItemDefaultBorderColor: backColorSettingInput.colorInput.text
            textInputItemBackgroundColor: foreColorSettingInput.colorInput.text
            textInputItemTextColor: lightColorSettingInput.colorInput.text
            textInputItemTextSize: regularFontSizeSetting.sliderBody.value
            textInputItemPlaceholderText: qsTr("于此确认密码")
            textInputItemPlaceholderColor: textColorSettingInput.colorInput.text
            textInput.echoMode: TextInput.Password
            textInput.maximumLength: 16
            x: regularFontSizeSetting.sliderBody.value * 2
            y: signPasswordInput.y + signPasswordInput.height + regularFontSizeSetting.sliderBody.value / 2
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value * 2
        }
        ButtonItem {
            id: signButton
            buttonItemRadius: componentRadiusSetting.sliderBody.value
            buttonItemBackgroundColor: brightColorSettingInput.colorInput.text
            buttonItemAnimationTime: animationTimeSetting.sliderBody.value
            buttonItemLabelText: qsTr("注册")
            buttonItemLabelColor: lightColorSettingInput.colorInput.text
            buttonItemLabelSize: Math.floor(regularFontSizeSetting.sliderBody.value / 4 * 5)
            function buttonItemClick() {
                let alterObject = Qt.createComponent("/components/Alter.qml").createObject(root, {
                    alterLabelSize: regularFontSizeSetting.sliderBody.value,
                    alterRadius: componentRadiusSetting.sliderBody.value,
                    alterBackgroundColor: foreColorSettingInput.colorInput.text,
                    alterAnimationTime: animationTimeSetting.sliderBody.value,
                    alterPauseTime: alterPauseTimeSetting.sliderBody.value,
                    alterLabelColor: lightColorSettingInput.colorInput.text
                });
                if (signSrcInput.textInput.length === 0) {
                    signSrcInput.textInput.focus = true;
                    alterObject.alterLabelText = "请输入服务地址";
                } else if (!new RegExp(/(((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[0-9]{1,2})|(([1-9a-zA-Z]+-*)+\.)+[a-zA-Z]+|([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}):(6553[0-5]|s|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[0-5][0-9]{4}|[0-9]{1,4})/).test(signSrcInput.textInput.text)) {
                    signSrcInput.textInput.focus = true;
                    alterObject.alterLabelText = "服务地址格式异常";
                } else if (signPasswordInput.textInput.length === 0) {
                    signPasswordInput.textInput.focus = true;
                    alterObject.alterLabelText = "请输入密码";
                } else if (signPasswordInputRepeat.textInput.length === 0) {
                    signPasswordInputRepeat.textInput.focus = true;
                    alterObject.alterLabelText = "请确认密码";
                } else if (signPasswordInput.textInput.text !== signPasswordInputRepeat.textInput.text) {
                    signPasswordInput.textInput.text = "";
                    signPasswordInputRepeat.textInput.text = "";
                    signPasswordInput.textInput.focus = true;
                    alterObject.alterLabelText = "密码须一致";
                } else {
                    alterObject.alterLabelText = "连接中";
                    let signSrcTextArray = signSrcInput.textInput.text.split(":");
                    let signTcpSocketHost = "";
                    for (let i = 0; i < signSrcTextArray.length - 1; i++) signTcpSocketHost += signSrcTextArray[i];
                    let signTcpSocketPort = parseInt(signSrcTextArray[signSrcTextArray.length - 1]);
                    signTcpSocket.connectToHost(signTcpSocketHost, signTcpSocketPort);
                }
            }
            x: regularFontSizeSetting.sliderBody.value * 2
            y: signPasswordInputRepeat.y + signPasswordInputRepeat.height + regularFontSizeSetting.sliderBody.value
            width: parent.width - x * 2
            height: regularFontSizeSetting.sliderBody.value / 2 * 5
        }
        LinkItem {
            id: signLeftLink
            x: regularFontSizeSetting.sliderBody.value * 2
            y: signButton.y + signButton.height + regularFontSizeSetting.sliderBody.value * 2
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
            y: signButton.y + signButton.height + regularFontSizeSetting.sliderBody.value * 2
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

    Settings {
        id: themeConfig
        category: "themeConfig"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/themeConfig.conf"
        property int windowRadius: 24
        property int componentRadius: 8
        property int regularFontSize: 16
        property int animationTime: 100
        property int alterPauseTime: 100
        property string backColor: "#222831"
        property string foreColor: "#393e46"
        property string brightColor: "#00adb5"
        property string lightColor: "#cbedde"
        property string textColor: "#687286"
        property string shadowColor: "#161821"
        property string nerdFont: "0xProto Nerd Font"
    }

    Settings {
        id: userInformation
        category: "userInformation"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userInformation.conf"
        property string uid
        property string userName
        property string headImagePath
    }

    Component.onCompleted: {
        let themeKeys = ["windowRadius", "componentRadius", "regularFontSize", "animationTime", "alterPauseTime", "backColor", "foreColor", "brightColor", "lightColor", "textColor", "shadowColor", "nerdFont"];
        let themeRes = false;
        for (let themekey of themeKeys)
            if (themeConfig.value(themekey, "NULL") === "NULL") {
                themeConfig.setValue(themekey, themeConfig[themekey]);
                themeRes = true;
            }
        if (themeRes) themeConfig.sync();
    }

    SHA256 {
        id: sha256;
    }
}
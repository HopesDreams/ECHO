# 主题包制作指南

## 关于主题包

主题包的本质是 `XML` 文件，用于描述软件中每个控件的 `QML` 样式。这意味着，主题包既可以是单文件，也可以是数个 `XML` 构成的 `文件夹`。主题包的后缀名必须是 `.themePackage`，否则无法被软件识别（除非您同样修改过客户端）。

## ID 与控件对应表

### 根窗口：/main

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `main` | [`WindowItem`](#基准窗口windowwindowitem) | 窗口本体。 |
| `mainLoader` | `Loader` | 内容加载器。 |
| `previousLink` | [`LinkItem`] | 上一步按钮。 |
| `nextLink` | [`LinkItem`] | 下一步按钮。 |

### 页面内容：/pages/

#### 语言选择：/pages/LanguageSelect

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `languageComboBox` | [`ComboBoxItem`](#下拉列表控件componentscomboboxitem) | 语言选择下拉菜单。 |

#### 注册：/pages/userSign

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `userSign` | `Rectangle` | 注册内容区域。 |
| `signSrcInput` | [`TextInputItem`](#单行文本输入框控件) | 服务端地址输入框。 |
| `signPasswordInput` | [`TextInputItem`](#单行文本输入框控件) | 密码输入框。 |
| `signPasswordInputRepeat` | [`TextInputItem`](#单行文本输入框控件) | 密码重复输入框。 |
| `signButton` | [`ButtonItem`](#按钮控件componentsbuttonitem) | 注册按钮。 |

#### 登录：/pages/userLogin

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `userLogin` | `Rectangle` | 登录内容区域。 |
| `loginSrcInput` | [`TextInputItem`](#单行文本输入框控件) | 服务端地址输入框。 |
| `loginUserInput` | [`TextInputItem`](#单行文本输入框控件) | UID 输入框。 |
| `loginPasswordInput` | [`TextInputItem`](#单行文本输入框控件) | 密码输入框。 |
| `loginButton` | [`ButtonItem`](#按钮控件componentsbuttonitem) | 登录按钮。 |

### 弹窗内容：/dialogWindows/

#### 电子邮箱认证弹窗：/dialogWindows/EmailVerify

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `emailVerify` | [`DialogWindowItem`](#基准弹窗windowdialogwindowitem) | 弹窗本体。 |
| `emailInput` | [`TextInputItem`](#单行文本输入框控件) | 邮箱输入框。 |
| `emailVerifyGetArea` | `Rectangle` | 验证区域。 |
| `emailVerifyCode` | [`TextInputItem`](#单行文本输入框控件) | 验证码输入框。 |
| `emailVerifyGetButton` | [`ButtonItem`](#按钮控件componentsbuttonitem) | 获取验证码按钮。 |
| `emailVerifyButton` | [`ButtonItem`](#按钮控件componentsbuttonitem) | 验证按钮。 |


### 自定义窗口：/window/

#### 基准窗口：/window/WindowItem

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `window` | `Window` | 窗口本体。 |
| `windowShadow` | `DropShadow` | 手动绘制的窗口阴影。 |
| `windowBackground` | `Rectangle` | 手动绘制的窗口背景。 |
| `topMenu` | `Rectangle` | 手动绘制的窗口标题栏。 |
| `topMenuMouseArea` | `MouseArea` | 窗口标题栏的鼠标监测区域。 |
| `quited` | [`iconButtonItem`](#图标按钮控件componentsiconbuttonitem) | 窗口关闭按钮。 |
| `maximize` | [`iconButtonItem`](#图标按钮控件componentsiconbuttonitem) | 窗口最大化按钮。 |
| `minimize` | [`iconButtonItem`](#图标按钮控件componentsiconbuttonitem) | 窗口最小化按钮。 |
| `windowTopLeftMouseArea` | `MouseArea` | 窗口左上角的鼠标监测区域。 |
| `windowTopRightMouseArea` | `MouseArea` | 窗口右上角的鼠标监测区域。 |
| `windowBottomLeftMouseArea` | `MouseArea` | 窗口左下角的鼠标监测区域。 |
| `windowBottomRightMouseArea` | `MouseArea` | 窗口右下角的鼠标监测区域。 |
| `windowTopMouseArea` | `MouseArea` | 窗口顶部的鼠标监测区域。 |
| `windowLeftMouseArea` | `MouseArea` | 窗口左边的鼠标监测区域。 |
| `windowRightMouseArea` | `MouseArea` | 窗口右边的鼠标监测区域。 |
| `windowBottomMouseArea` | `MouseArea` | 窗口底部的鼠标监测区域。 |

#### 基准弹窗：/window/DialogWindowItem

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `dialogWindow` | `Window` | 弹窗本体。 |
| `dialogWindowShadow` | `DropShadow` | 手动绘制的弹窗阴影。 |
| `dialogWindowBackground` | `Rectangle` | 手动绘制的弹窗背景。 |
| `dialogWindowTopMenu` | `Rectangle` | 手动绘制的弹窗标题栏。 |
| `quited` | [`iconButtonItem`](#图标按钮控件componentsiconbuttonitem) | 弹窗关闭按钮。 |

### 自定义控件：/components/

#### 气泡弹窗控件：/components/AlterItem

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `alterItem` | `Rectangle` | 弹窗本体。 |
| `alterItemParallelAnimation` | `SequentialAnimation` | 弹窗动画。 |
| `alterItemLabel` | `Text` | 弹窗文本。 |

| 标识符 | 数据类型 | 描述 |
| :--- | :--- | :--- |
| `alterItemAnimationTime` | `int` | 弹窗动画时长。 |
| `alterItemLabelSize` | `int` | 弹窗文本尺寸。 |
| `alterItemPauseTime` | `int` | 弹窗停留时间/字。 |
| `alterItemRadius` | `int` | 弹窗圆角尺寸。 |
| `alterItemBackgroundColor` | `string` | 弹窗背景颜色。 |
| `alterItemLabelColor` | `string` | 弹窗文本颜色。 |

#### 按钮控件：/components/ButtonItem

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `buttonItem` | `Rectangle` | 按钮本体。 |
| `buttonItemParallelAnimation` | `ParallelAnimation` | 鼠标移入时的背景动画。 |
| `buttonItemParallelAnimationReverse` | `ParallelAnimation` | 鼠标移出时的背景动画。 |
| `buttonItemLabel` | `Text` | 按钮文本。 |
| `buttonItemLabelParallelAnimation` | `ParallelAnimation` | 鼠标移入时的文本动画。 |
| `buttonItemLabelParallelAnimationReverse` | `ParallelAnimation` | 鼠标移出时的文本动画。 |
| `buttonItemMouseArea` | `MouseArea` | 按钮的鼠标监测区域。 |

| 标识符 | 数据类型 | 描述 |
| :--- | :--- | :--- |
| `buttonItemAnimationTime` | `int` | 按钮动画时长。 |
| `buttonItemLabelSize` | `int` | 按钮图标尺寸。 |
| `buttonItemRadius` | `int` | 按钮圆角尺寸。 |
| `buttonItemBackgroundColor` | `string` | 按钮背景颜色。 |
| `buttonItemBackgroundHoverColor` | `string` | 鼠标移入时的按钮背景颜色。 |
| `buttonItemLabelColor` | `string` | 按钮文本颜色。 |
| `buttonItemLabelHoverColor` | `string` | 鼠标移入时的按钮文本颜色。 |

#### 下拉列表控件：/components/ComboBoxItem

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `comboBoxItem` | `Rectangle` | 下拉列表本体。 |
| `comboBoxItemListView` | `ListView` | 下拉列表。 |
| `comboBoxItemListViewDelegate` | `Rectangle` | 下拉列表项。 |
| `comboBoxItemListViewText` | `Text` | 下拉列表项文本。 |
| `comboBoxItemValue` | `Text` | 下拉列表当前选项。 |
| `comboBoxItemListViewMouseArea` | `MouseArea` | 下拉列表项的鼠标监测区域。 |
| `comboBoxItemonExitedMouseArea` | `MouseArea` | 下拉列表的鼠标移出监测区域。 |
| `comboBoxItemClickedMouseArea` | `MouseArea` | 下拉列表的鼠标点击监测区域。 |

| 标识符 | 数据类型 | 描述 |
| :--- | :--- | :--- |
| `comboBoxItemFontSize` | `int` | 下拉列表文本尺寸。 |
| `comboBoxItemRadius` | `int` | 下拉列表圆角尺寸。 |
| `comboBoxItemBackgroundColor` | `string` | 下拉列表背景颜色。 |
| `comboBoxItemBackgroundSelectColor ` | `string` | 下拉列表选中项背景颜色。 |
| `comboBoxItemTextColor` | `string` | 下拉列表文本颜色。 |
| `comboBoxItemTextSelectColor` | `string` | 下拉列表选中项文本颜色。 |

#### 图标按钮控件：/components/IconButtonItem

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `iconButtonItem` | `Rectangle` | 按钮本体。 |
| `iconButtonIconMetrics` | `TextMetrics` | 按钮图标度量指标。 |
| `iconButtonItemParallelAnimation` | `ParallelAnimation` | 鼠标移入时的背景动画。 |
| `iconButtonItemParallelAnimationReverse` | `ParallelAnimation` | 鼠标移出时的背景动画。 |
| `iconButtonIcon` | `Text` | 按钮图标。 |
| `iconButtonIconParallelAnimation` | `ParallelAnimation` | 鼠标移入时的图标动画。 |
| `iconButtonIconParallelAnimationReverse` | `ParallelAnimation` | 鼠标移出时的图标动画。 |
| `iconButtonItemMouseArea` | `MouseArea` | 按钮的鼠标监测区域。 |

| 标识符 | 数据类型 | 描述 |
| :--- | :--- | :--- |
| `iconButtonItemAnimationTime` | `int` | 按钮动画时长。 |
| `iconButtonItemIconSize` | `int` | 按钮图标尺寸。 |
| `iconButtonItemRadius` | `int` | 按钮圆角尺寸。 |
| `iconButtonItemBackgroundColor` | `string` | 按钮背景颜色。 |
| `iconButtonItemBackgroundHoverColor` | `string` | 鼠标移入时的按钮背景颜色。 |
| `iconButtonItemIconColor` | `string` | 按钮图标颜色。 |
| `iconButtonItemIconFontFamily` | `string` | 按钮图标字体。 |
| `iconButtonItemIconHoverColor` | `string` | 鼠标移入时的按钮图标颜色。 |

#### 链接控件：/components/LinkItem

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `linkItem` | `Text` | 链接本体。 |
| `linkItemParallelAnimation` | `ParallelAnimation` | 鼠标移入时的背景动画。 |
| `linkItemParallelAnimationReverse` | `ParallelAnimation` | 鼠标移出时的背景动画。 |
| `linkItemMouseArea` | `MouseArea` | 链接的鼠标监测区域。 |

| 标识符 | 数据类型 | 描述 |
| :--- | :--- | :--- |
| `linkItemAnimationTime` | `int` | 链接动画时长。 |
| `linkItemSize` | `int` | 链接文本尺寸。 |
| `linkItemColor` | `string` | 链接文本颜色。 |
| `linkItemHoverColor` | `string` | 鼠标移入时的链接文本颜色。 |

#### 单行文本输入框控件

| ID | QML 类 | 描述 |
| :--- | :--- | :--- |
| `textInputItem` | `Rectangle` | 输入框边框。 |
| `textInputBody` | `Rectangle` | 输入框背景。 |
| `textInput` | `TextInput` | 输入框本体。 |
| `textInputPlaceholder` | `Text` | 输入框提示文本。 |

| 标识符 | 数据类型 | 描述 |
| :--- | :--- | :--- |
| `textInputItemLabelSize` | `int` | 输入框文本尺寸。 |
| `textInputItemRadius` | `int` | 输入框圆角尺寸。 |
| `textInputItemBackgroundColor` | `string` | 输入框背景颜色。 |
| `textInputItemDefaultBorderColor` | `string` | 未选中时的输入框边框颜色。 |
| `textInputItemFocusBorderColor` | `string` | 选中时的输入框边框颜色。 |
| `textInputItemLabelColor` | `string` | 输入框文本颜色。 |
| `textInputItemPlaceholderColor` | `string` | 输入框提示文本颜色。 |
# macOS 输入法上下文恢复系统设计文档

## 项目目标

开发一个 macOS 菜单栏应用，实现：

> 根据“输入上下文”自动恢复用户离开时的输入法状态。

核心目标：

- 不再基于 App 强制切换输入法
- 而是恢复用户离开该上下文时的输入法状态
- 尽可能减少用户对“当前输入法状态”的关注

---

# 一、痛点背景

macOS 默认输入法系统存在以下问题：

| 问题 | 描述 |
|---|---|
| App 级输入法记忆不稳定 | 不同 App 行为不一致 |
| Electron/WebView 支持差 | Cursor / VSCode / Chrome 容易失效 |
| 输入框上下文丢失 | 切换输入框时输入法被重置 |
| 程序员场景极易出问题 | 中英文频繁切换 |

典型场景：

```text
1. Xcode 中输入中文注释
2. 切到微信回复消息
3. 再切回 Xcode
4. 输入法被强制恢复为英文
```

用户真正希望的是：

```text
回到 Xcode 时：
恢复离开时的输入法状态
```

而不是：

```text
进入 Xcode 永远英文
```

---

# 二、产品定位

## 产品本质

这是一个：

# “输入法上下文状态恢复系统”

不是：

# “按 App 自动切换输入法工具”

---

# 三、核心设计思想

## 正确的状态模型

错误模型：

```text
输入法属于 App
```

正确模型：

```text
输入法属于当前工作上下文
```

因此：

```text
离开上下文：
保存输入法状态

回到上下文：
恢复输入法状态
```

---

# 四、MVP 目标

第一版只实现：

## App + Window 级状态恢复

不做：

- 输入框级恢复
- DOM 级恢复
- 光标位置级恢复
- AI 推断

---

# 五、系统架构

## 1. 核心模块

```text
InputSourceManager
ContextDetector
StateStore
EventObserver
RuleEngine
MenuBarUI
```

## 2. 模块职责

### InputSourceManager

负责：

- 获取当前输入法
- 切换输入法
- 获取输入法列表

API：

```swift
TISCopyCurrentKeyboardInputSource()
TISSelectInputSource()
```

### ContextDetector

负责：

- 获取当前 App
- 获取当前窗口
- 生成 ContextKey

### StateStore

负责：

- 保存上下文输入法状态
- 持久化
- 查询

### EventObserver

负责监听：

- App 激活
- 窗口切换
- 焦点变化

### RuleEngine

负责：

- 默认输入法规则
- fallback 逻辑

例如：

```text
Xcode → 英文
微信 → 中文
```

### MenuBarUI

负责：

- 菜单栏状态
- 开关
- 调试信息

---

# 六、核心状态机

## 1. 状态流转

```text
用户切换焦点

↓
记录旧上下文输入法

↓
检测新上下文

↓
查询历史状态

↓
恢复输入法
```

## 2. 核心逻辑

### 离开上下文

```swift
store[currentContextKey] = currentInputSourceID
```

### 进入新上下文

```swift
if store.has(contextKey) {
    restore(savedInputSource)
} else {
    applyDefaultRule()
}
```

---

# 七、ContextKey 设计

## 第一版（推荐）

```swift
bundleID + windowTitle
```

示例：

```text
com.apple.dt.Xcode + MyProject.xcodeproj
com.google.Chrome + ChatGPT
```

优点：

- 简单
- 可读
- 易调试

缺点：

- 同标题窗口可能冲突

但 MVP 足够。

## 第二版

增加：

```swift
AXWindowID
```

## 第三版（未来）

增加：

```swift
focusedElementRole
focusedElementIdentifier
```

实现：

- 输入框级恢复

---

# 八、输入法管理

## 获取当前输入法

使用：

```swift
TISCopyCurrentKeyboardInputSource()
```

获取：

```swift
kTISPropertyInputSourceID
```

示例：

```text
com.apple.keylayout.ABC
com.apple.inputmethod.SCIM.ITABC
```

## 切换输入法

使用：

```swift
TISSelectInputSource()
```

---

# 九、监听系统事件

## App 切换监听

```swift
NSWorkspace.shared.notificationCenter
```

监听：

```swift
didActivateApplicationNotification
```

## Accessibility API

需要：

```text
系统设置
→ 隐私与安全
→ 辅助功能
```

授权。

## Window/Focus 监听

使用：

```swift
AXObserver
AXUIElement
```

监听：

```text
kAXFocusedWindowChangedNotification
kAXFocusedUIElementChangedNotification
```

---

# 十、推荐恢复策略

## 优先级

```text
1. 上下文历史状态
2. App 默认规则
3. 不处理
```

## 示例

| App | 默认输入法 |
|---|---|
| Xcode | ABC |
| Terminal | ABC |
| Cursor | ABC |
| 微信 | 中文 |
| Chrome | 不处理 |

---

# 十一、输入法恢复防抖

必须实现。

否则：

```text
焦点切换
→ 连续触发
→ 输入法疯狂闪烁
```

## 推荐方案

```swift
DispatchWorkItem debounce
```

延迟：

```text
100ms ~ 250ms
```

---

# 十二、关键难点

## 1. Electron App

包括：

- Cursor
- VSCode
- Discord
- Slack

问题：

```text
Accessibility 信息不稳定
```

建议：

```text
第一版只做 App + Window 级
```

## 2. Secure Input

密码框会导致：

```text
无法切换输入法
```

属于系统限制。

## 3. 输入法切换异步

切换输入法不是同步完成。

因此：

```swift
切换后不要立刻读取状态
```

---

# 十三、建议的数据结构

## 内存缓存

```swift
[ContextKey: InputSourceID]
```

## 持久化

推荐：

```swift
UserDefaults
```

后期：

```swift
SQLite
```

## 示例

```json
{
  "com.apple.dt.Xcode::MyProject": "com.apple.keylayout.ABC",
  "com.tencent.xinWeChat::Chat": "com.apple.inputmethod.SCIM.ITABC"
}
```

---

# 十四、菜单栏设计

## 图标状态

| 状态 | 图标 |
|---|---|
| 正常 | 输入法图标 |
| 暂停 | 灰色 |
| 错误 | 红点 |

## 菜单项

```text
✓ 启用上下文恢复
✓ 启用默认规则
✓ 调试模式

当前上下文：
Xcode / MyProject

当前输入法：
ABC

恢复状态：
已启用
```

---

# 十五、推荐开发顺序

# Phase 1

## 基础能力

- 获取输入法
- 切换输入法
- App 切换监听

# Phase 2

## Window 级恢复

- Accessibility
- Window title
- ContextKey

# Phase 3

## 持久化

- UserDefaults

# Phase 4

## Rule Engine

- 默认输入法规则

# Phase 5

## 菜单栏 UI

- 状态展示
- Debug

---

# 十六、后续高级能力

## 输入框级恢复

例如：

```text
Chrome 地址栏 → 英文
网页 textarea → 中文
```

## AI 推断输入法

例如：

```text
检测当前字符类型
自动预测
```

不推荐早期做。

## 黑名单机制

某些 App 禁止恢复：

```text
密码框
远程桌面
VMware
```

---

# 十七、推荐技术栈

| 能力 | 技术 |
|---|---|
| UI | SwiftUI |
| 菜单栏 | AppKit |
| 系统监听 | AppKit |
| Accessibility | AXUIElement |
| 输入法 API | Carbon |
| 持久化 | UserDefaults |

---

# 十八、建议项目结构

```text
Sources/
├── App/
├── Core/
│   ├── Context/
│   ├── InputSource/
│   ├── Observer/
│   ├── Rules/
│   └── Store/
├── UI/
├── Utils/
└── Resources/
```

---

# 十九、建议 MVP 验收标准

## 必须满足

### Xcode

```text
离开时中文
回来恢复中文
```

### Terminal

```text
离开时英文
回来恢复英文
```

### 微信

```text
始终恢复最近状态
```

## 不允许

```text
输入法闪烁
死循环切换
频繁误恢复
```

---

# 二十、最终目标

真正理想状态：

```text
用户无需再关注当前输入法状态
```

系统自动维护：

```text
输入法 == 当前上下文语义
```

而不是：

```text
输入法 == 当前 App
```

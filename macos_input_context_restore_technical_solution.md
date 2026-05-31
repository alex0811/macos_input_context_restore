# macOS 输入法上下文恢复技术方案

## 1. 目标与边界

本方案基于 `macos_input_context_restore_design.md`，落地一个 macOS 菜单栏应用：

- 在用户离开当前输入上下文时记录输入法状态。
- 在用户回到该上下文时恢复之前的输入法状态。
- MVP 只支持 App + Window 级上下文，不做输入框、DOM、光标位置或 AI 推断。

第一版的上下文定义为：

```text
ContextKey = bundleID + normalizedWindowTitle
```

当无法获取窗口标题时降级为：

```text
ContextKey = bundleID + "__app__"
```

## 2. 技术栈

| 能力 | 方案 |
|---|---|
| 应用形态 | macOS Menu Bar App |
| UI | SwiftUI + AppKit `NSStatusItem` |
| App 激活监听 | `NSWorkspace` notification |
| 窗口 / 焦点监听 | Accessibility `AXObserver` |
| 输入法读取 / 切换 | Carbon Text Input Source Services |
| 持久化 | `UserDefaults` + Codable |
| 日志 | `os.Logger` |
| 测试 | XCTest，核心逻辑用 mock 做单元测试 |

核心依赖框架：

```swift
import AppKit
import SwiftUI
import Carbon
import ApplicationServices
import OSLog
```

## 3. 模块划分

建议项目结构：

```text
Sources/
├── App/
│   ├── InputContextRestoreApp.swift
│   └── AppDelegate.swift
├── Core/
│   ├── Coordinator/
│   │   └── ContextRestoreCoordinator.swift
│   ├── Context/
│   │   ├── ContextDetector.swift
│   │   ├── ContextKey.swift
│   │   └── ContextSnapshot.swift
│   ├── InputSource/
│   │   ├── InputSource.swift
│   │   └── InputSourceManager.swift
│   ├── Observer/
│   │   ├── AppActivationObserver.swift
│   │   ├── AccessibilityFocusObserver.swift
│   │   └── InputSourceChangeObserver.swift
│   ├── Rules/
│   │   ├── RestoreDecision.swift
│   │   └── RuleEngine.swift
│   └── Store/
│       ├── StoredState.swift
│       └── StateStore.swift
├── UI/
│   ├── MenuBarController.swift
│   ├── StatusMenuViewModel.swift
│   └── DebugPanelView.swift
└── Utils/
    ├── Debouncer.swift
    └── AXValueReader.swift
```

### 3.1 ContextRestoreCoordinator

系统主编排器，负责把事件、上下文、存储、规则和输入法切换串起来。

职责：

- 持有当前上下文 `currentContext`。
- 持有最近一次可信输入法 `lastObservedInputSourceID`。
- 响应 App / Window / Focus / InputSource 事件。
- 对焦点变化做防抖。
- 在上下文切换时保存旧上下文状态。
- 查询新上下文目标输入法并触发恢复。
- 处理自触发输入法切换，避免死循环。

建议接口：

```swift
final class ContextRestoreCoordinator {
    func start()
    func stop()
    func setEnabled(_ enabled: Bool)
    func handlePotentialContextChange(reason: ContextChangeReason)
    func handleInputSourceChanged(_ sourceID: String)
}
```

### 3.2 InputSourceManager

封装 Carbon API，避免业务层直接接触 `TISInputSource`。

职责：

- 获取当前输入法 ID。
- 枚举可选输入法。
- 按 ID 切换输入法。
- 切换前检查目标是否存在。
- 切换后延迟验证，不同步读取。

建议接口：

```swift
protocol InputSourceManaging {
    func currentInputSourceID() -> String?
    func availableInputSources() -> [InputSource]
    func selectInputSource(id: String) -> Bool
    func inputSourceExists(id: String) -> Bool
}
```

实现要点：

- `TISCopyCurrentKeyboardInputSource()` 获取当前输入法。
- `TISCopyInputSourceForLanguage` 不适合直接做 ID 精确切换，建议枚举并匹配 `kTISPropertyInputSourceID`。
- `TISSelectInputSource()` 返回成功只代表提交了切换请求，不代表输入法已立即完成切换。

### 3.3 ContextDetector

负责生成当前上下文快照。

职责：

- 通过 `NSWorkspace.shared.frontmostApplication` 获取前台 App。
- 通过 `AXUIElementCreateApplication(pid)` 获取 Accessibility App Element。
- 读取 `kAXFocusedWindowAttribute`。
- 从 focused window 读取 `kAXTitleAttribute`。
- 生成稳定的 `ContextKey`。

建议模型：

```swift
struct ContextSnapshot: Equatable, Codable {
    let bundleID: String
    let appName: String
    let processID: pid_t
    let windowTitle: String?
    let key: ContextKey
    let capturedAt: Date
}

struct ContextKey: Hashable, Codable {
    let bundleID: String
    let windowTitle: String

    var rawValue: String {
        "\(bundleID)::\(windowTitle)"
    }
}
```

窗口标题规范化规则：

- 去掉首尾空白。
- 连续空白折叠为一个空格。
- 空标题统一为 `__app__`。
- 标题最多保留 120 个字符，避免异常长标题污染存储。

### 3.4 EventObserver

事件来源分三类。

| 事件 | 来源 | 用途 |
|---|---|---|
| App 激活 | `NSWorkspace.didActivateApplicationNotification` | 发现 App 切换 |
| Window / Focus 变化 | `AXObserver` | 发现窗口或焦点切换 |
| 输入法变化 | `NSTextInputContext.keyboardSelectionDidChangeNotification` | 捕获用户手动切换输入法 |

App 激活后需要重新绑定当前 App 的 `AXObserver`：

```text
App activated
↓
Create AXUIElement for pid
↓
Create AXObserver
↓
Observe focused window / focused UI element changed
↓
Add run loop source
```

只监听当前前台 App 即可，MVP 不需要对所有运行中 App 建观察器。

### 3.5 StateStore

MVP 使用 `UserDefaults` 持久化，内存保留一份 dictionary。

建议数据结构：

```swift
struct StoredState: Codable {
    var version: Int
    var contextStates: [String: StoredContextState]
    var appRules: [String: String]
    var disabledBundleIDs: Set<String>
    var preferences: Preferences
}

struct StoredContextState: Codable {
    let inputSourceID: String
    let appName: String
    let windowTitle: String
    let updatedAt: Date
}

struct Preferences: Codable {
    var isRestoreEnabled: Bool
    var isDefaultRuleEnabled: Bool
    var isDebugModeEnabled: Bool
    var debounceMilliseconds: Int
}
```

写入策略：

- 内存状态立即更新。
- `UserDefaults` 写入做 500ms 防抖。
- 每次 App 即将退出时强制 flush。

### 3.6 RuleEngine

恢复决策只做三层优先级：

```text
1. 黑名单 / 暂停 / Secure Input 场景：不处理
2. ContextKey 历史状态：恢复历史输入法
3. App 默认规则：恢复默认输入法
4. 其他：不处理
```

建议接口：

```swift
enum RestoreDecision: Equatable {
    case restore(inputSourceID: String, reason: String)
    case noOp(reason: String)
}

protocol RuleEvaluating {
    func decision(
        for context: ContextSnapshot,
        storedState: StoredState,
        availableInputSourceIDs: Set<String>
    ) -> RestoreDecision
}
```

默认规则示例：

```text
com.apple.dt.Xcode -> com.apple.keylayout.ABC
com.apple.Terminal -> com.apple.keylayout.ABC
com.microsoft.VSCode -> com.apple.keylayout.ABC
com.tencent.xinWeChat -> 中文输入法 ID
```

Chrome 建议 MVP 默认不处理，只依赖历史状态。

## 4. 核心状态流

### 4.1 启动流程

```text
App launch
↓
Load StoredState
↓
Check Accessibility permission
↓
Start AppActivationObserver
↓
Start InputSourceChangeObserver
↓
Detect initial context
↓
Record currentContext and lastObservedInputSourceID
↓
Start MenuBar UI
```

如果没有 Accessibility 权限：

- 仍然可读取前台 App。
- 上下文降级为 App 级。
- 菜单栏显示权限异常。
- 提供“打开系统设置”入口。

### 4.2 用户手动切换输入法

```text
Input source changed notification
↓
If restoreInProgress == true:
    update lastObservedInputSourceID only
    return
↓
Update lastObservedInputSourceID
↓
If currentContext exists:
    store[currentContext] = newInputSourceID
```

这样用户在同一个窗口内切换输入法后，不必等到离开窗口才保存。

### 4.3 App / Window / Focus 变化

```text
System event
↓
Debounce 150ms
↓
Detect newContext
↓
If newContext == currentContext:
    return
↓
Save currentContext with lastObservedInputSourceID
↓
currentContext = newContext
↓
Ask RuleEngine for RestoreDecision
↓
If decision is restore and target != currentInputSource:
    restoreInProgress = true
    TISSelectInputSource(target)
    after 250ms:
        lastObservedInputSourceID = currentInputSourceID()
        restoreInProgress = false
```

### 4.4 防抖与防循环

必须同时做三件事：

- 焦点事件防抖：`100ms ~ 250ms`，默认 `150ms`。
- ContextKey 相同则不恢复。
- 自己触发的输入法切换用 `restoreInProgress` 标记，避免被当成用户手动切换。

建议 `Debouncer`：

```swift
final class Debouncer {
    private var workItem: DispatchWorkItem?
    private let delay: TimeInterval
    private let queue: DispatchQueue

    func schedule(_ block: @escaping () -> Void) {
        workItem?.cancel()
        let item = DispatchWorkItem(block: block)
        workItem = item
        queue.asyncAfter(deadline: .now() + delay, execute: item)
    }
}
```

## 5. 权限与系统限制

### 5.1 Accessibility 权限

检测：

```swift
AXIsProcessTrusted()
```

请求：

```swift
AXIsProcessTrustedWithOptions([
    kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
] as CFDictionary)
```

未授权时不要反复弹窗，只在菜单中显示状态和入口。

### 5.2 Secure Input / 密码框

MVP 使用 Accessibility 做 best effort 检测：

- focused element role/subrole 命中 secure text field 时不恢复。
- 读取 AX 信息失败时不强行切换。

系统级 Secure Input 无法完全可靠绕过，属于产品限制，需要在 Debug UI 中可见。

### 5.3 Electron / WebView

Electron App 的 AX 信息不稳定，第一版策略：

- 能拿到 window title 就使用 window title。
- 拿不到就降级为 App 级。
- 频繁变化的标题只影响 ContextKey，不做 DOM 级补偿。

## 6. 菜单栏 UI

菜单项建议：

```text
✓ 启用上下文恢复
✓ 启用默认规则
✓ 调试模式

当前上下文：
Xcode / MyProject.xcodeproj

当前输入法：
ABC

最近恢复：
com.apple.dt.Xcode::MyProject.xcodeproj -> ABC

权限：
Accessibility 已授权

操作：
重置当前上下文状态
打开系统设置
退出
```

状态图标：

| 状态 | 表现 |
|---|---|
| 正常 | 当前输入法缩写或默认图标 |
| 暂停 | 灰色图标 |
| 权限缺失 | 图标角标 / 菜单提示 |
| 恢复失败 | Debug 中展示失败原因 |

## 7. 错误处理策略

| 场景 | 处理 |
|---|---|
| 目标输入法不存在 | 删除该 context 的无效状态，继续走 App 默认规则，否则 no-op |
| AX 获取窗口失败 | 降级为 App 级 ContextKey |
| AX 权限缺失 | App 级运行，菜单提示授权 |
| 输入法切换失败 | 记录日志，不重试超过 1 次 |
| 焦点事件风暴 | 防抖 + 相同 ContextKey 过滤 |
| 自己 App 获得焦点 | 忽略自身 bundleID |
| 标题为空 | 使用 `__app__` |
| 标题过长或频繁变化 | 截断；后续版本再做规则化 |

## 8. 测试方案

### 8.1 单元测试

必须覆盖：

- `ContextKey` 标题规范化。
- `StateStore` 读写和版本兼容。
- `RuleEngine` 优先级。
- `ContextRestoreCoordinator` 状态切换。
- `restoreInProgress` 不会把自触发切换误判为用户切换。
- 目标输入法不存在时走 fallback。

核心逻辑必须依赖 protocol，测试时用 mock：

```swift
final class MockInputSourceManager: InputSourceManaging { ... }
final class MockContextDetector: ContextDetecting { ... }
final class MockStateStore: StateStoring { ... }
```

### 8.2 手工验收

MVP 验收矩阵：

| 场景 | 预期 |
|---|---|
| Xcode 中文注释 -> 微信 -> 回 Xcode | 回 Xcode 恢复中文 |
| Terminal 英文命令 -> 微信 -> 回 Terminal | 回 Terminal 恢复英文 |
| 微信内切中文 -> Xcode -> 回微信 | 微信恢复中文 |
| Xcode 两个不同窗口切换 | 按窗口标题分别恢复 |
| Chrome 页面标题可读 | 按页面标题恢复历史状态 |
| Cursor / VSCode 标题不可读 | 降级 App 级，不崩溃 |
| 密码框 / Secure Field | 不主动切换 |
| 快速连续切窗口 | 不闪烁、不死循环 |

## 9. 开发里程碑

### Phase 1：输入法基础能力

交付：

- `InputSourceManager`
- 获取当前输入法。
- 枚举输入法。
- 按 ID 切换输入法。
- 基础单元测试。

验收：

- 菜单或日志能展示当前输入法 ID。
- 可手动调用切换到 ABC / 中文输入法。

### Phase 2：上下文检测

交付：

- `ContextDetector`
- Accessibility 权限检测。
- App + Window title 生成 ContextKey。
- 无权限 / 无标题降级逻辑。

验收：

- Xcode、Terminal、微信、Chrome 能输出稳定 ContextKey。

### Phase 3：事件监听与协调器

交付：

- `AppActivationObserver`
- `AccessibilityFocusObserver`
- `InputSourceChangeObserver`
- `ContextRestoreCoordinator`
- 防抖和防循环逻辑。

验收：

- App / Window 切换时能保存旧 context 并恢复新 context。
- 快速切换不会出现明显闪烁。

### Phase 4：持久化和规则

交付：

- `StateStore`
- `RuleEngine`
- 默认规则配置。
- 黑名单配置。

验收：

- 退出 App 后重启，历史状态仍可恢复。
- 没有历史状态时能应用 App 默认规则。

### Phase 5：菜单栏 UI 与 Debug

交付：

- `NSStatusItem` 菜单栏入口。
- 开关项。
- 当前上下文 / 当前输入法 / 最近恢复状态展示。
- 权限入口。
- 重置当前上下文状态。

验收：

- 用户可以暂停恢复。
- 用户可以看到当前系统判断和恢复结果。
- 权限缺失时有明确提示。

## 10. MVP 不做的事

- 不做输入框级 ContextKey。
- 不解析 Chrome DOM。
- 不监听键盘输入内容。
- 不做 AI 预测。
- 不做复杂规则编辑器。
- 不做 iCloud 同步。

## 11. 主要风险与规避

| 风险 | 影响 | 规避 |
|---|---|---|
| AX 信息不稳定 | ContextKey 不准 | 降级 App 级，Debug 可见 |
| 输入法切换异步 | 误读状态 | 切换后延迟验证 |
| 自触发事件循环 | 闪烁 / 死循环 | `restoreInProgress` + ContextKey 去重 |
| 窗口标题包含隐私 | 持久化敏感标题 | 后续提供 hash 模式；MVP 本地存储且 Debug 明示 |
| 用户未授权 Accessibility | Window 级不可用 | App 级运行 + 菜单提示 |
| 输入法 ID 因系统变化失效 | 恢复失败 | 恢复前校验可用输入法 |

## 12. 推荐首版验收标准

首版可以认为完成的条件：

- 安装并授权 Accessibility 后，菜单栏 App 可后台运行。
- Xcode / Terminal / 微信至少三个 App 的 App + Window 级状态恢复稳定。
- 用户手动切换输入法后，当前 context 的状态会被更新。
- 快速切换窗口不会出现持续闪烁或死循环。
- 退出并重启 App 后历史状态仍然生效。
- 没有 Accessibility 权限时不会崩溃，能降级和提示。


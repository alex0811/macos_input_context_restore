import SwiftUI

struct DashboardView: View {
    @ObservedObject var viewModel: DashboardViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header
            HStack {
                Image(systemName: "keyboard")
                    .font(.title3)
                Text("InputContextRestore")
                    .font(.headline)
                Spacer()
            }

            Divider()

            // Status
            StatusRow(label: "上下文", value: viewModel.currentContext)
            StatusRow(label: "输入法", value: viewModel.currentInputSource)
            StatusRow(label: "最近恢复", value: viewModel.lastRestore)
            StatusRow(label: "已记录", value: "\(viewModel.storedCount) 个上下文")
            StatusRow(label: "Accessibility", value: viewModel.accessibilityStatus)

            if viewModel.accessibilityStatus == "未授权" {
                Text("⚠️ 授权后需重启应用生效")
                    .font(.system(size: 10))
                    .foregroundColor(.orange)
            }

            Divider()

            // Toggles
            Toggle("启用自动恢复", isOn: $viewModel.isEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
            Toggle("启用默认规则", isOn: $viewModel.isDefaultRuleEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)

            Divider()

            // Actions
            HStack {
                Button("重置当前上下文") {
                    viewModel.resetCurrentContext()
                }
                .controlSize(.small)

                if viewModel.accessibilityStatus == "未授权" {
                    Button("打开系统设置") {
                        viewModel.openAccessibilitySettings()
                    }
                    .controlSize(.small)
                }

                Spacer()

                Button("退出") {
                    NSApplication.shared.terminate(nil)
                }
                .controlSize(.small)
            }
        }
        .padding(12)
        .frame(width: 280)
    }
}

struct StatusRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .foregroundColor(.secondary)
                .frame(width: 65, alignment: .trailing)
                .font(.system(size: 11))
            Text(value)
                .font(.system(size: 11))
                .lineLimit(2)
                .textSelection(.enabled)
            Spacer()
        }
    }
}

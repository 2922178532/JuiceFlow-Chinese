import ServiceManagement
import SwiftUI

/// 设置（⌘,）：登录启动、告警、精确模式、更新。
struct SettingsView: View {
    @Environment(ProcessService.self) private var processes
    @Environment(UpdateService.self) private var updates

    @AppStorage("alertsEnabled") private var alertsEnabled = true
    @AppStorage("alertSensitivity") private var sensitivityRaw = AlertSensitivity.normal.rawValue

    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    var body: some View {
        Form {
            Section("通用") {
                Toggle("登录时启动 JuiceFlow", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        updateLoginItem(enabled)
                    }
                if let loginItemError {
                    Text(loginItemError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Toggle("用电池时 App 异常耗电则提醒", isOn: $alertsEnabled)
                Picker("灵敏度", selection: $sensitivityRaw) {
                    ForEach(AlertSensitivity.allCases) { sensitivity in
                        Text(sensitivity.label).tag(sensitivity.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(!alertsEnabled)
            } header: {
                Text("告警")
            } footer: {
                Text("仅在用电池且持续高功耗时触发告警。同一 App 触发后 30 分钟内不再提醒。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("测量") {
                LabeledContent("能耗影响") {
                    measureStatus
                }
                if processes.powerMetrics.state == .running {
                    Button("移除 powermetrics 授权…", role: .destructive) {
                        Task { await processes.powerMetrics.removeAuthorization() }
                    }
                }
            }

            Section {
                LabeledContent("版本 \(UpdateService.currentVersion)") {
                    updateStatus
                }
            } header: {
                Text("更新")
            } footer: {
                Text(UpdateService.isBundled
                     ? "每日检查 GitHub 发布。安装更新时旧版本会移到废纸篓并重新启动。"
                     : "非 .app 包运行时无法更新（开发模式）。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize()
    }

    @ViewBuilder
    private var updateStatus: some View {
        switch updates.phase {
        case .idle:
            Button("检查更新…") { Task { await updates.check() } }
                .disabled(!UpdateService.isBundled)
        case .checking:
            Label("正在检查…", systemImage: "hourglass")
                .foregroundStyle(.secondary)
        case .upToDate:
            HStack(spacing: 10) {
                Label("已是最新", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Button("检查更新…") { Task { await updates.check() } }
            }
        case .available(let release):
            Button("安装 \(release.version)…") { Task { await updates.install() } }
                .buttonStyle(.borderedProminent)
                .help(release.notes.isEmpty ? "版本说明见 GitHub。" : release.notes)
        case .installing:
            Label("正在安装…", systemImage: "hourglass")
                .foregroundStyle(.secondary)
        case .failed(let message, let pageURL):
            HStack(spacing: 10) {
                Label("失败", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(message)
                if let pageURL {
                    Button("打开发布页") { NSWorkspace.shared.open(pageURL) }
                }
            }
        }
    }

    @ViewBuilder
    private var measureStatus: some View {
        switch processes.powerMetrics.state {
        case .running:
            Label("精确模式已开启（powermetrics）", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.teal)
        case .unavailable:
            Button("开启精确模式…") {
                Task { await processes.powerMetrics.installAuthorizationAndStart() }
            }
        case .probing:
            Label("正在验证…", systemImage: "hourglass")
                .foregroundStyle(.secondary)
        case .failed:
            Label("错误 — 已回退到估算模式", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
    }

    private func updateLoginItem(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginItemError = nil
        } catch {
            loginItemError = "无法修改设置：\(error.localizedDescription)"
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

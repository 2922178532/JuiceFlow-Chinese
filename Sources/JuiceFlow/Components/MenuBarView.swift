import AppKit
import SwiftUI

/// 菜单栏标签：始终显示实时系统功耗（瓦）。
struct MenuBarLabel: View {
    @Environment(BatteryService.self) private var battery

    var body: some View {
        let snap = battery.snapshot
        HStack(spacing: 3) {
            Image(systemName: "bolt.fill")
            Text(labelText(snap))
                .monospacedDigit()
        }
    }

    private func labelText(_ snap: BatterySnapshot) -> String {
        // 优先用 SMC 即时系统功耗；不可用时回退到 2 分钟滑动平均。
        if let watts = snap.systemWatts ?? snap.referenceDrainWatts ?? battery.smoothedDrainWatts,
           watts > 0 {
            return String(format: "%.1f W", watts)
        }
        return "…"
    }
}

/// 菜单栏弹出面板：紧凑电量、续航、Top 5 耗电 App、快捷入口。
struct MenuBarView: View {
    @Environment(BatteryService.self) private var battery
    @Environment(ProcessService.self) private var processes
    @Environment(UpdateService.self) private var updates
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        let snap = battery.snapshot
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                BatteryGauge(snapshot: snap, size: 62)
                VStack(alignment: .leading, spacing: 2) {
                    Text(headline(snap))
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(subline(snap))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("最耗电")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                if processes.apps.isEmpty {
                    Text("正在测量…")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                } else {
                    ForEach(Array(processes.apps.prefix(5))) { app in
                        row(app)
                    }
                }
            }

            if case .available(let release) = updates.phase {
                Button {
                    Task { await updates.install() }
                } label: {
                    Label("更新到 \(release.version)", systemImage: "sparkles")
                        .font(.caption)
                }
                .buttonStyle(.link)
            } else if case .installing = updates.phase {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("正在更新…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            HStack {
                Button("打开 JuiceFlow") {
                    NSApp.setActivationPolicy(.regular)
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button {
                    openSettings()
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Image(systemName: "gearshape")
                }
                .help("设置")
                Button("退出") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 300)
        .animation(.default, value: processes.apps)
        .onAppear {
            processes.syncViewers()
            updates.checkIfStale()
        }
        .onDisappear { processes.syncViewers() }
    }

    private func row(_ app: AppPower) -> some View {
        HStack(spacing: 8) {
            Group {
                if let icon = app.icon {
                    Image(nsImage: icon).resizable().scaledToFit()
                } else {
                    let glyph = DaemonGlyph.forApp(app)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(glyph.color.opacity(0.16))
                        .overlay {
                            Image(systemName: glyph.symbol)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(glyph.color)
                        }
                }
            }
            .frame(width: 18, height: 18)

            Text(app.name)
                .font(.callout)
                .lineLimit(1)
            if app.isRunaway {
                Image(systemName: "flame.fill")
                    .font(.caption2)
                    .foregroundStyle(.red)
            }
            if app.isBackgroundActive {
                Image(systemName: "moon.fill")
                    .font(.caption2)
                    .foregroundStyle(.indigo)
            }
            Spacer(minLength: 8)
            Text(app.displayValue)
                .font(.callout.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(app.displayColor)
                .contentTransition(.numericText())
        }
    }

    private func headline(_ snap: BatterySnapshot) -> String {
        switch snap.state {
        case .discharging:
            battery.estimatedAutonomyHours.map { "剩余 \(TimeFormat.hours($0))" } ?? "用电池中"
        case .charging:
            snap.timeRemainingMinutes.map { "\(TimeFormat.hours(Double($0) / 60)) → 100 %" } ?? "充电中"
        case .full:
            "电池已充满"
        case .pluggedNotCharging:
            "充电已暂停"
        }
    }

    private func subline(_ snap: BatterySnapshot) -> String {
        let drain = battery.smoothedDrainWatts.map { String(format: "%.1f W", $0) } ?? "…"
        switch snap.state {
        case .discharging:
            return "\(snap.percentage) % · 平均 \(drain)"
        case .charging, .full, .pluggedNotCharging:
            let autonomy = battery.estimatedAutonomyHours
                .map { "拔掉后约 \(TimeFormat.hours($0))" } ?? "功耗 \(drain)"
            return "\(snap.percentage) % · \(autonomy)"
        }
    }
}

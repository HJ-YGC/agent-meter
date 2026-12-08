import AppKit
import ServiceManagement
import SwiftUI

struct MenuContentView: View {
    @ObservedObject var store: UsageStore
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    var body: some View {
        VStack(spacing: 14) {
            header

            if let snapshot = store.snapshot {
                VStack(spacing: 10) {
                    if !snapshot.primaryWindows.isEmpty {
                        windowSection(title: "전체 사용 한도", windows: snapshot.primaryWindows)
                    }
                    if !snapshot.modelWindows.isEmpty {
                        windowSection(title: "모델별 주간 한도", windows: snapshot.modelWindows)
                    }
                    if let extra = snapshot.extraUsage, extra.isEnabled {
                        extraUsageCard(extra)
                    }
                }
            } else if store.isLoading {
                loadingView
            } else {
                emptyView
            }

            if let error = store.errorMessage {
                errorView(error)
            }

            footer
        }
        .padding(16)
        .frame(width: 368)
        .fixedSize(horizontal: false, vertical: true)
        .task {
            if store.snapshot == nil {
                await store.refresh()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text("Claude Meter")
                    .font(.headline)
                Text(statusSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let plan = store.snapshot?.planType {
                Text(plan.uppercased())
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.orange.opacity(0.14), in: Capsule())
                    .foregroundStyle(.orange)
            }
        }
    }

    private func windowSection(title: String, windows: [UsageSnapshot.QuotaWindow]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))

            HStack(spacing: 10) {
                ForEach(windows) { window in
                    windowCard(window)
                }
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
    }

    private func windowCard(_ window: UsageSnapshot.QuotaWindow) -> some View {
        HStack(spacing: 10) {
            Gauge(value: Double(window.remainingPercent), in: 0...100) {
                EmptyView()
            } currentValueLabel: {
                Text("\(window.remainingPercent)%")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(gaugeColor(forRemaining: window.remainingPercent))
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text(window.label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Text("\(window.remainingPercent)% 남음")
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if let resetsAt = window.resetsAt {
                    Text("\(resetsAt, style: .relative)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else {
                    Text("사용 내역 없음")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.background.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
    }

    private func extraUsageCard(_ extra: UsageSnapshot.ExtraUsage) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "plus.circle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("추가 사용량(Extra Usage) 활성화됨")
                    .font(.caption.weight(.semibold))
                if let used = extra.usedCredits, let limit = extra.monthlyLimit {
                    Text(String(format: "사용 %.2f / 한도 %.2f", used, limit))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else if let percent = extra.usedPercent {
                    Text("\(percent)% 사용")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(10)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 11))
    }

    private var loadingView: some View {
        VStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
            Text("Claude 사용량을 불러오는 중…")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 120)
    }

    private var emptyView: some View {
        VStack(spacing: 10) {
            Image(systemName: "gauge.open.with.lines.needle.33percent")
                .font(.title)
                .foregroundStyle(.secondary)
            Text("아직 불러온 사용량이 없습니다.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("사용량 불러오기") {
                Task { await store.refresh() }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 120)
    }

    private func errorView(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.caption)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Divider()
            HStack {
                Button {
                    Task { await store.refresh() }
                } label: {
                    Label("새로고침", systemImage: "arrow.clockwise")
                }
                .disabled(store.isLoading)

                Spacer()

                Menu {
                    Button {
                        toggleLaunchAtLogin()
                    } label: {
                        Label(
                            launchAtLogin ? "로그인 시 실행 끄기" : "로그인 시 실행",
                            systemImage: launchAtLogin ? "checkmark.circle.fill" : "circle"
                        )
                    }
                    Divider()
                    Button("Claude Meter 종료") {
                        NSApplication.shared.terminate(nil)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            if let loginItemError {
                Text(loginItemError)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var statusSubtitle: String {
        if store.isLoading { return "업데이트 중" }
        if let lastUpdated = store.lastUpdated {
            return "업데이트 \(lastUpdated.formatted(date: .omitted, time: .shortened))"
        }
        return "메뉴 막대 사용량 확인"
    }

    private func gaugeColor(forRemaining remainingPercent: Int) -> Color {
        switch remainingPercent {
        case ...15: return .red
        case ...40: return .orange
        default: return .blue
        }
    }

    private func toggleLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
            loginItemError = nil
        } catch {
            loginItemError = "로그인 항목 변경 실패: \(error.localizedDescription)"
        }
    }
}

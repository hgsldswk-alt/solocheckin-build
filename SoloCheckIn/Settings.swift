import StoreKit
import SwiftUI
import UIKit

struct Settings: View {
    static var feedbackURL: URL {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        return URL(string: "mailto:2522855586@qq.com?subject=Solo%20Check-In%20\(version)%20Feedback")!
    }
    @EnvironmentObject var model: AppModel
    @Environment(\.openURL) private var openURL
    @State private var clear = false
    var body: some View {
        Screen(title: L.t("settings.title")) {
            if !Launch.isFree {
                Button { model.showPaywall() } label: {
                    HStack(spacing: 12) {
                        Glyph(name: "lock.open.fill", tone: .sky)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L.t(model.data.entitlement.purchasedPro ? "purchase.premium" : "purchase.title"))
                                .font(.headline).foregroundStyle(Palette.ink)
                            Text(L.t(model.data.entitlement.purchasedPro ? "purchase.owned" : "purchase.once"))
                                .font(.subheadline).foregroundStyle(Palette.muted)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundStyle(Palette.action)
                    }
                    .modifier(Surface(fill: .clear))
                    .background {
                        RoundedRectangle(cornerRadius: 19)
                            .fill(LinearGradient(colors: [Palette.sky, .white], startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("settings.paywall")
            }
            VStack(alignment: .leading, spacing: 5) {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    IconRow(title: L.t("settings.notifications"), subtitle: L.t(model.capability),
                            symbol: "bell", tone: .sun, arrow: true)
                }.buttonStyle(.plain).accessibilityIdentifier("settings.notifications")
                if StrongAlarm.supported {
                    Divider()
                    PrimaryButton(title: L.t(model.data.alarmWanted ? "notice.disableAlarm" : "notice.enableAlarm"),
                                  symbol: "alarm", id: "settings.alarm", primary: false) {
                        Task { await model.enableAlarm() }
                    }
                }
                Divider()
                Button {
                    model.tab = 0
                    model.homePath = [.time]
                } label: {
                    IconRow(title: L.t("settings.own"), symbol: "clock", tone: .sun, arrow: true)
                }.buttonStyle(.plain).accessibilityIdentifier("settings.own")
            }.modifier(Surface())
            VStack(alignment: .leading, spacing: 5) {
                RouteRow(title: L.t("history.title"), symbol: "calendar", id: "settings.history", route: .history, tone: .mint)
                Divider()
                RouteRow(title: L.t("sms.title"), symbol: "message", id: "settings.sms", route: .messages, tone: .mint)
                Divider()
                RouteRow(title: L.t("premium.settings"), symbol: "slider.horizontal.3", id: "settings.premium",
                         route: .premiumSettings, tone: .sun)
                Divider()
                RouteRow(title: L.t("share.title"), symbol: "square.and.arrow.up", id: "settings.share", route: .share(nil))
                Divider()
                RouteRow(title: L.t("code.title"), symbol: "doc.on.clipboard", id: "settings.codes", route: .codes)
                if !Launch.testing {
                    PasteButton(payloadType: String.self) { values in
                        if let value = values.first { previewCode(value) }
                    }
                    .buttonBorderShape(.capsule)
                    .frame(minHeight: 44)
                    .accessibilityLabel(L.t("code.paste"))
                    .accessibilityIdentifier("settings.paste")
                } else if let value = ProcessInfo.processInfo.environment["SOLO_TEST_CODE"] {
                    PrimaryButton(title: L.t("code.paste"), symbol: "doc.on.clipboard", id: "settings.paste", primary: false) {
                        previewCode(value)
                    }
                }
            }.modifier(Surface())
            VStack(alignment: .leading, spacing: 5) {
                RouteRow(title: L.t("settings.privacy"), symbol: "lock", id: "settings.privacy", route: .privacy)
                Divider()
                Link(destination: Settings.feedbackURL) {
                    IconRow(title: L.t("settings.feedback"), subtitle: "2522855586@qq.com", symbol: "envelope", tone: .sky, arrow: true)
                }.buttonStyle(.plain).accessibilityIdentifier("settings.feedback")
                Divider()
                Button { clear = true } label: {
                    IconRow(title: L.t("settings.clear"), symbol: "trash", tone: .neutral, arrow: true)
                }.buttonStyle(.plain).accessibilityIdentifier("settings.clear")
            }.modifier(Surface())
            if !model.data.revoke.isEmpty { Footnote(text: L.t("contacts.revokePending")) }
        }
        .toolbar(.hidden, for: .navigationBar)
        .alert(L.t("settings.clear"), isPresented: $clear) {
            Button(L.t("common.cancel"), role: .cancel) {}
            Button(L.t("settings.clearConfirm"), role: .destructive) { Task { await model.clear() } }
        } message: { Text(L.t("settings.clearDetail")) }
    }

    private func previewCode(_ value: String) {
        model.pendingCodeText = value
        model.settingsPath.append(.codes)
    }
}

struct HistoryView: View {
    @EnvironmentObject var model: AppModel
    @State private var days = 0
    @State private var fullHistoryPreview = false
    @State private var showingStats = false
    @State private var exporting = false
    var body: some View {
        Screen(title: L.t("history.title"), subtitle: L.f("history.total", model.data.distinctDays.count)) {
            let milestones = [7, 30].filter { model.data.distinctDays.count >= $0 && !model.data.seenMilestones.contains($0) }
            ForEach(milestones, id: \.self) { count in
                PrimaryButton(title: L.f("share.milestoneTitle", count), symbol: "sun.max", id: "milestone.\(count)", primary: false, tone: .mint) {
                    Task {
                        await model.change { $0.seenMilestones.insert(count) }
                        model.settingsPath.append(.share(count))
                    }
                }
            }
            if model.pro || fullHistoryPreview {
                Picker(L.t("history.filter"), selection: $days) {
                    Text(L.t("history.week")).tag(7)
                    Text(L.t("history.month")).tag(30)
                    Text(L.t("history.all")).tag(0)
                }.pickerStyle(.segmented).accessibilityIdentifier("history.filter")
            } else {
                PrimaryButton(title: L.t("history.all"), symbol: "calendar", id: "history.all", primary: false) {
                    model.offerPremium(.fullHistory) {
                        if await model.usePremium(.fullHistory) { fullHistoryPreview = true }
                    }
                }
            }
            PrimaryButton(title: L.t("history.stats"), symbol: "chart.bar.xaxis", id: "history.stats", primary: false) {
                if showingStats { showingStats = false }
                else {
                    model.offerPremium(.statistics) {
                        if await model.usePremium(.statistics) { showingStats = true }
                    }
                }
            }.disabled(model.data.history.isEmpty)
            if showingStats { stats }
            if entries.isEmpty {
                VStack(spacing: 8) {
                    EmptyIllustration(symbol: "calendar")
                    Footnote(text: L.t("history.empty"))
                    PrimaryButton(title: L.t("home.tab"), symbol: "house", id: "history.home", primary: false) {
                        model.tab = 0
                        model.homePath = []
                    }
                }.modifier(Surface())
            }
            LazyVStack(spacing: 9) {
                ForEach(entries) { check in
                    IconRow(title: L.stamp(check.clicked),
                            subtitle: L.t(check.window.timing(at: check.clicked) == .overdue ? "home.late" : "home.done"),
                            symbol: "checkmark.circle", tone: .mint)
                    .modifier(Surface())
                    .accessibilityElement(children: .combine).accessibilityIdentifier("history.entry")
                }
            }
            PrimaryButton(title: L.t("history.export"), symbol: "square.and.arrow.up", id: "history.export", primary: false) {
                model.offerPremium(.csvExport) { await export() }
            }.disabled(exporting || model.data.history.isEmpty)
        }
    }

    private var entries: [CheckIn] {
        let limit = model.pro || fullHistoryPreview ? days : Entitlement.freeHistoryDays
        guard limit > 0 else { return model.data.history }
        let calendar = model.rule.calendar
        let cutoff = calendar.date(byAdding: .day, value: 1 - limit, to: calendar.startOfDay(for: model.now)) ?? model.now
        return model.data.history.filter { $0.clicked >= cutoff }
    }

    private var stats: some View {
        let history = model.data.history
        let onTime = history.filter { $0.window.timing(at: $0.clicked) != .overdue }.count
        let late = history.count - onTime
        return VStack(alignment: .leading, spacing: 10) {
            Text(L.t("history.stats")).font(.headline)
            statBar("history.onTimeCount", count: onTime, total: history.count, color: Palette.mint)
            statBar("history.lateCount", count: late, total: history.count, color: Palette.orange)
        }.modifier(Surface())
    }

    private func statBar(_ key: String, count: Int, total: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(L.f(key, count)).font(.subheadline)
            ProgressView(value: Double(count), total: Double(max(1, total))).tint(color).accessibilityHidden(true)
        }
    }

    @MainActor private func export() async {
        guard !exporting else { return }
        let history = model.data.history
        guard !history.isEmpty else { return }
        exporting = true
        defer { exporting = false }
        do {
            let file = try await Task.detached {
                let formatter = ISO8601DateFormatter()
                let header = [L.t("history.exportTime"), L.t("history.exportDeadline"), L.t("history.exportResult")].joined(separator: ",")
                let lines = history.map {
                    [formatter.string(from: $0.clicked), formatter.string(from: $0.window.deadline),
                     L.t($0.window.timing(at: $0.clicked) == .overdue ? "home.late" : "home.done")].joined(separator: ",")
                }
                return try await ExportFile.write(([header] + lines).joined(separator: "\r\n") + "\r\n", extension: "csv")
            }.value
            if await model.usePremium(.csvExport) {
                model.requestShare([file])
            } else { try? FileManager.default.removeItem(at: file) }
        } catch { model.error = "error.share" }
    }
}

struct PaywallView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var purchases: Purchases
    var welcome = false

    var body: some View {
        Screen(title: L.t("purchase.title")) {
            HeroCard(symbol: "house.fill") {
                Text(L.t("purchase.lead")).font(.title2.bold())
                if model.data.entitlement.purchasedPro {
                    StatusPill(title: L.t("purchase.owned"), symbol: "checkmark.seal", tone: .mint)
                } else if model.pro {
                    let remaining = model.data.entitlement.remainingDays(at: model.now)
                    if remaining > 0 { Footnote(text: L.f("purchase.legacyRemaining", remaining)) }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                feature("contacts", symbol: "person.3", tone: .mint)
                feature("trips", symbol: "figure.hiking", tone: .sky)
                feature("history", symbol: "calendar", tone: .sun)
                feature("stats", symbol: "chart.bar.xaxis", tone: .mint)
                feature("export", symbol: "square.and.arrow.up", tone: .sky)
                feature("widgets", symbol: "rectangle.on.rectangle", tone: .sun)
                feature("reminders", symbol: "bell.badge", tone: .mint)
                feature("themes", symbol: "paintpalette", tone: .sky)
            }.modifier(Surface())
            comparison
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        .toolbar {
            if welcome {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { model.showingWelcomeOffer = false } label: {
                        Label(L.t("purchase.continueFree"), systemImage: "xmark")
                            .labelStyle(.titleAndIcon)
                            .font(.subheadline.weight(.semibold))
                    }.accessibilityIdentifier("purchase.continueFree")
                }
            }
        }
        .onChange(of: model.pro) { _, unlocked in
            if welcome && unlocked { model.showingWelcomeOffer = false }
        }
        .task { await purchases.load() }
    }

    private func feature(_ key: String, symbol: String, tone: Tone) -> some View {
        IconRow(title: L.t("purchase.feature.\(key)"), subtitle: L.t("purchase.benefit.\(key)"),
                symbol: symbol, tone: tone)
    }

    private var comparison: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
            GridRow {
                Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
                Text(L.t("purchase.free"))
                Text(L.t("purchase.premium")).foregroundStyle(Palette.action)
            }.font(.headline)
            Divider().gridCellUnsizedAxes(.horizontal)
            comparisonRow("purchase.feature.contacts", "purchase.oneContact", "purchase.more")
            comparisonRow("purchase.feature.trips", "purchase.oneTrip", "purchase.more")
            comparisonRow("history.title", "history.week", "history.all")
            comparisonRow("purchase.feature.widgets", "purchase.basicWidget", "purchase.allWidgets")
            comparisonRow("purchase.feature.reminders", "purchase.basicReminder", "purchase.extraReminder")
        }.modifier(Surface(fill: Palette.sky.opacity(0.64)))
    }

    private func comparisonRow(_ label: String, _ free: String, _ paid: String) -> some View {
        GridRow {
            Text(L.t(label)).fontWeight(.medium)
            Text(L.t(free)).foregroundStyle(Palette.muted)
            Text(L.t(paid)).foregroundStyle(Palette.action)
        }.font(.footnote)
    }

    private var actions: some View {
        VStack(spacing: 3) {
            if !model.data.entitlement.purchasedPro {
                PrimaryButton(title: buyTitle, symbol: "checkmark.seal", id: "purchase.buy",
                              detail: L.t("purchase.once")) {
                    Task { await purchases.buyPro() }
                }.disabled(!Launch.testing && (purchases.pro == nil || purchases.busy))
            }
            Footnote(text: L.t("purchase.noCharge"))
            Button {
                Task { await purchases.restore() }
            } label: {
                Text(L.t("purchase.restore")).font(.subheadline.weight(.semibold)).frame(minHeight: 44)
            }.accessibilityIdentifier("purchase.restore").disabled(purchases.busy)
            if purchases.busy { ProgressView() }
            if let message = purchases.message { Footnote(text: L.t(message)) }
            if !Launch.testing && purchases.pro == nil && purchases.message == "purchase.unavailable" {
                Button(L.t("purchase.retryPrice")) { Task { await purchases.load() } }
                    .font(.subheadline).frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 19).padding(.top, 10)
        .frame(maxWidth: 580).frame(maxWidth: .infinity)
        .background(.regularMaterial)
    }

    private var buyTitle: String {
        if Launch.testing { return L.f("purchase.buy", "US$4.99") }
        return purchases.pro.map { L.f("purchase.buy", $0.displayPrice) } ?? L.t("purchase.priceUnavailable")
    }
}

struct PrivacyView: View {
    var body: some View {
        Screen(title: L.t("settings.privacy")) {
            VStack(alignment: .leading, spacing: 12) {
                IconRow(title: L.t("privacy.local"), subtitle: L.t("privacy.localBody"), symbol: "iphone")
                Divider()
                IconRow(title: L.t("privacy.cloud"), subtitle: L.t("privacy.cloudBody"), symbol: "lock.icloud", tone: .mint)
                Divider()
                IconRow(title: L.t("privacy.delivery"), subtitle: L.t("contacts.network"), symbol: "bell", tone: .sun)
                Divider()
                IconRow(title: L.t("settings.clear"), subtitle: L.t("settings.clearDetail"), symbol: "trash")
            }.modifier(Surface())
            Footnote(text: L.t("privacy.widget"))
        }
    }
}

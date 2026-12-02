import SwiftUI
import WidgetKit

struct PremiumSettingsView: View {
    @EnvironmentObject var model: AppModel
    @State private var preparingReminder = false

    var body: some View {
        Screen(title: L.t("premium.settings")) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("purchase.feature.themes")).font(.headline)
                ForEach(AppTheme.allCases, id: \.rawValue) { theme in
                    let selected = model.data.premium.theme == theme
                    Button { select(theme) } label: {
                        IconRow(title: L.t("premium.theme.\(theme.rawValue)"),
                                symbol: selected ? "checkmark.circle.fill" : "paintpalette",
                                tone: theme.tone, arrow: !selected)
                    }.buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("premium.theme.\(theme.rawValue)")
                }
            }.modifier(Surface())

            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("purchase.feature.widgets")).font(.headline)
                widgetRow(.homeWidget, title: "premium.homeWidget", icon: "rectangle.on.rectangle")
                widgetRow(.lockWidget, title: "premium.lockWidget", icon: "lock")
                widgetRow(.widgetStyle, title: "premium.widgetStyle", icon: "circle.lefthalf.filled")
                if model.data.premium.alternateWidgetStyle {
                    Button(L.t("premium.defaultWidget")) { setDefaultWidgetStyle() }.frame(minHeight: 44)
                }
                Footnote(text: L.t("premium.widgetHelp"))
            }.modifier(Surface())

            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("purchase.feature.reminders")).font(.headline)
                ForEach(ExtraReminder.allCases, id: \.rawValue) { reminder in
                    reminderRow(reminder)
                }
                Footnote(text: L.t("premium.reminderHelp"))
            }.modifier(Surface())
        }
    }

    private func select(_ theme: AppTheme) {
        guard theme != model.data.premium.theme else { return }
        if theme == .sky {
            Task { await model.change { $0.premium.theme = .sky } }
        } else {
            model.offerPremium(.theme) {
                await model.usePremium(.theme) { state, _ in state.premium.theme = theme }
            }
        }
    }

    private func widgetRow(_ feature: PremiumFeature, title: String, icon: String) -> some View {
        let options = model.data.premium
        let enabled = model.pro || options.allowsWidget(feature, pro: false)
        return Button {
            if !model.pro && options.allowsWidget(feature, pro: false) {
                model.message = "premium.widgetReady"
            } else if model.pro && feature != .widgetStyle {
                model.message = "premium.widgetReady"
            } else {
                model.offerPremium(feature) {
                    let success = await model.usePremium(feature, consume: false) { state, pro in
                        if feature == .widgetStyle { state.premium.alternateWidgetStyle.toggle() }
                        if !pro { state.premium.enableWidgetPreview(feature) }
                    }
                    if success {
                        WidgetCenter.shared.reloadAllTimelines()
                        model.message = "premium.widgetReady"
                    }
                }
            }
        } label: {
            IconRow(title: L.t(title), subtitle: enabled && !model.pro ? L.t("premium.widgetReady") : nil,
                    symbol: icon, tone: .sky, arrow: true)
        }.buttonStyle(.plain).accessibilityIdentifier("premium.\(feature.rawValue)")
    }

    private func setDefaultWidgetStyle() {
        Task {
            await model.change {
                $0.premium.alternateWidgetStyle = false
                $0.premium.widgetPreviews.remove(.widgetStyle)
            }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func reminderRow(_ reminder: ExtraReminder) -> some View {
        let options = model.data.premium
        let preview = reminder.previewWindow(in: options)
        let pending = preview != nil && model.data.plan.windows(around: model.now).contains { window in
            window.id == preview && reminder.date(for: window) > model.now && !model.data.hasChecked(window, at: model.now)
        }
        let active = (model.pro && reminder.enabled(in: options)) || pending
        return Button {
            if active {
                Task {
                    await model.change { state in reminder.update(&state.premium) }
                    await model.notices.personal(model.data, now: model.now)
                }
            } else {
                model.offerPremium(reminder.feature) { await enable(reminder) }
            }
        } label: {
            IconRow(title: L.t("premium.reminder.\(reminder.rawValue)"),
                    subtitle: active ? L.t("premium.reminderOn") : nil,
                    symbol: active ? "bell.fill" : "bell.badge", tone: .sun, arrow: true)
        }.buttonStyle(.plain).disabled(preparingReminder)
            .accessibilityIdentifier("premium.\(reminder.feature.rawValue)")
    }

    private func enable(_ reminder: ExtraReminder) async {
        guard !preparingReminder else { return }
        preparingReminder = true
        defer { preparingReminder = false }
        if !model.pro { await model.notices.allow() }
        let preview = await model.notices.nextExtraReminder(reminder, state: model.data, now: model.now)?.id
        guard model.pro || preview != nil else {
            model.message = "premium.reminderUnavailable"
            return
        }
        if await model.usePremium(reminder.feature, change: { state, pro in
            reminder.update(&state.premium, enabled: pro, preview: pro ? nil : preview)
        }) {
            await model.notices.personal(model.data, now: model.now)
        }
    }
}

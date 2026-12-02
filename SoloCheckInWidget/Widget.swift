import AppIntents
import SwiftUI
import WidgetKit

struct CheckInWidgetEntry: TimelineEntry {
    var date: Date
    var checked: Date?
    var feature: PremiumFeature?
    var permitted = true

    init(date: Date, state: CheckInState? = nil, family: WidgetFamily = .systemSmall) {
        self.date = date
        let settings = state?.premium ?? PremiumSettings()
        let pro = state?.entitlement.hasPro(at: date) ?? Launch.isFree
        switch family {
        case .systemSmall:
            if settings.alternateWidgetStyle && settings.allowsWidget(.widgetStyle, pro: pro) { feature = .widgetStyle }
        case .accessoryCircular, .accessoryRectangular, .accessoryInline: feature = .lockWidget
        default: feature = .homeWidget
        }
        permitted = settings.allowsWidget(feature, pro: pro)
        if permitted { checked = state?.checkIn(at: date)?.clicked }
    }
}

struct CheckInWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> CheckInWidgetEntry { CheckInWidgetEntry(date: .now, family: context.family) }

    func getSnapshot(in context: Context, completion: @escaping (CheckInWidgetEntry) -> Void) {
        Task {
            let date = Date()
            let state = try? await LocalStore.read()
            completion(CheckInWidgetEntry(date: date, state: state, family: context.family))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CheckInWidgetEntry>) -> Void) {
        Task {
            let now = Date()
            let state = try? await LocalStore.read()
            let rule = state?.plan.current.rule ?? DailyRule()
            let windows = state?.plan.windows(around: now) ?? []
            let entitlementEnd = state?.entitlement.trialEnd ?? .distantPast
            let changes = ([rule.followingDay(after: now), entitlementEnd] + windows.flatMap {
                [$0.opens, $0.deadline, $0.expiry.addingTimeInterval(1)]
            }).filter { $0 > now && $0.timeIntervalSince(now) < 36 * 3600 }
            let entries = ([now] + Array(Set(changes)).sorted()).map { date in
                CheckInWidgetEntry(date: date, state: state, family: context.family)
            }
            completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(6 * 3600))))
        }
    }
}

struct CheckInWidgetView: View {
    let entry: CheckInWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if family == .accessoryInline {
                Label(L.t(entry.permitted ? entry.checked == nil ? "home.check" : "home.done" : "widget.openApp"),
                      systemImage: statusIcon)
            } else if family == .accessoryCircular {
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: statusIcon).font(.title3)
                }
                .accessibilityLabel(L.t(entry.permitted ? entry.checked == nil ? "home.check" : "home.done" : "widget.openApp"))
            } else if family == .accessoryRectangular {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.t("app.name")).font(.caption.weight(.semibold))
                    Label(L.t(entry.permitted ? entry.checked == nil ? "home.check" : "home.done" : "widget.openApp"),
                          systemImage: statusIcon).font(.caption2)
                }.frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Label(L.t("app.name"), systemImage: "house.fill")
                        .font(.caption.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    if family == .systemLarge {
                        Image(systemName: "checkmark.shield")
                            .font(.system(size: 66, weight: .light)).accessibilityHidden(true)
                    }
                    Spacer(minLength: 0)
                    if !entry.permitted {
                        Label(L.t("widget.openApp"), systemImage: statusIcon).font(.subheadline)
                    } else if let date = entry.checked {
                        Label(L.f("home.doneAt", L.clock(date)), systemImage: statusIcon)
                            .font(.headline).foregroundStyle(Color(red: 0.12, green: 0.38, blue: 0.30))
                    } else {
                        if let feature = entry.feature {
                            Button(intent: PremiumWidgetCheckInIntent(feature: feature)) { checkLabel }
                                .accessibilityIdentifier("widget.check")
                        } else {
                            Button(intent: CheckInIntent()) { checkLabel }.accessibilityIdentifier("widget.check")
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .buttonStyle(.borderedProminent)
                .tint(entry.feature == .widgetStyle ? .teal : Color(red: 0.14, green: 0.42, blue: 0.63))
            }
        }
        .containerBackground(for: .widget) {
            let start = entry.feature == .widgetStyle ? Color(red: 0.79, green: 0.92, blue: 0.85)
                : Color(red: 0.89, green: 0.95, blue: 0.99)
            LinearGradient(colors: [start, Color(red: 1, green: 0.97, blue: 0.92)],
                           startPoint: .topTrailing, endPoint: .bottomLeading)
        }
        .widgetURL(url)
    }

    private var statusIcon: String {
        if !entry.permitted { return "arrow.up.right" }
        return entry.checked == nil ? "checkmark.circle" : "checkmark.circle.fill"
    }

    private var checkLabel: some View {
        Label(L.t("home.check"), systemImage: "checkmark.circle").font(.headline)
    }

    private var url: URL? {
        if let feature = entry.feature {
            if !entry.permitted { return URL(string: "solocheckin://widget/\(feature.rawValue)") }
            if feature == .lockWidget && entry.checked == nil {
                return URL(string: "solocheckin://widget-check/\(feature.rawValue)")
            }
        }
        return URL(string: "solocheckin://check")
    }
}

@main
struct SoloCheckInWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SoloCheckInWidget", provider: CheckInWidgetProvider()) { entry in
            CheckInWidgetView(entry: entry)
        }
        .configurationDisplayName(L.t("widget.title"))
        .description(L.t("widget.description"))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

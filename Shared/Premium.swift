import Foundation

enum PremiumFeature: String, Codable, Hashable, Sendable {
    case fullHistory, statistics, csvExport, settingsExport, theme
    case homeWidget, lockWidget, widgetStyle, advanceReminder, followUpReminder

    var isWidget: Bool { self == .homeWidget || self == .lockWidget || self == .widgetStyle }
}

enum AppTheme: String, Codable, CaseIterable, Sendable {
    case sky, mint, sunset
}

enum ExtraReminder: String, CaseIterable, Sendable {
    case advance, followUp

    var feature: PremiumFeature { self == .advance ? .advanceReminder : .followUpReminder }

    func date(for window: Window) -> Date {
        window.deadline.addingTimeInterval(self == .advance ? -15 * 60 : 10 * 60)
    }

    func enabled(in settings: PremiumSettings) -> Bool {
        self == .advance ? settings.advanceReminder : settings.followUpReminder
    }

    func previewWindow(in settings: PremiumSettings) -> String? {
        self == .advance ? settings.advancePreviewWindow : settings.followUpPreviewWindow
    }

    func update(_ settings: inout PremiumSettings, enabled: Bool = false, preview: String? = nil) {
        switch self {
        case .advance:
            settings.advanceReminder = enabled
            settings.advancePreviewWindow = preview
        case .followUp:
            settings.followUpReminder = enabled
            settings.followUpPreviewWindow = preview
        }
    }
}

struct PremiumSettings: Codable {
    var used: Set<PremiumFeature> = []
    var widgetPreviews: Set<PremiumFeature> = []
    var theme: AppTheme = .sky
    var alternateWidgetStyle = false
    var advanceReminder = false
    var followUpReminder = false
    var advancePreviewWindow: String?
    var followUpPreviewWindow: String?

    func allowsWidget(_ feature: PremiumFeature?, pro: Bool) -> Bool {
        guard let feature else { return true }
        return feature.isWidget && (pro || (widgetPreviews.contains(feature) && !used.contains(feature)))
    }

    mutating func enableWidgetPreview(_ feature: PremiumFeature) {
        if feature.isWidget && !used.contains(feature) { widgetPreviews.insert(feature) }
    }
}

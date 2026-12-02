import Foundation

struct MessageSettings: Codable, Equatable {
    static let maxTemplates = 6
    static let maxLength = 300

    var recipients = ""
    var okTemplates: [String]?
    var helpTemplates: [String]?
    var okIndex = 0
    var helpIndex = 0
    var afterCheckIn = false

    var oks: [String] { okTemplates?.isEmpty == false ? okTemplates! : [L.t("sms.ok.default"), L.t("sms.ok.default2")] }
    var helps: [String] { helpTemplates?.isEmpty == false ? helpTemplates! : [L.t("sms.help.default")] }
    var ok: String { oks[min(max(okIndex, 0), oks.count - 1)] }
    var help: String { helps[min(max(helpIndex, 0), helps.count - 1)] }

    var numbers: [String] {
        recipients.components(separatedBy: CharacterSet(charactersIn: ",，、;；\n"))
            .map { $0.components(separatedBy: .whitespaces).joined() }
            .filter { $0.count >= 3 }
            .prefix(10).map { $0 }
    }

    static func fill(_ template: String, name: String, time: Date?) -> String {
        let shown = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let clock = time.map { $0.formatted(date: .omitted, time: .shortened) } ?? Date().formatted(date: .omitted, time: .shortened)
        return template
            .replacingOccurrences(of: "{name}", with: shown.isEmpty ? L.t("sms.me") : shown)
            .replacingOccurrences(of: "{time}", with: clock)
    }
}

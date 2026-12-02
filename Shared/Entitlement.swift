import Foundation

struct Entitlement: Codable, Equatable {
    var firstOpen = Date()
    var proStartedAt: Date?
    var trialClaimedAt: Date?
    var purchasedPro = false
    var trialDays = 0

    static let legacyTrialDays = 30
    static let freeHistoryDays = 7

    init(firstOpen: Date = Date(), proStartedAt: Date? = nil, trialClaimedAt: Date? = nil,
         purchasedPro: Bool = false, trialDays: Int = 0) {
        self.firstOpen = firstOpen
        self.proStartedAt = proStartedAt
        self.trialClaimedAt = trialClaimedAt
        self.purchasedPro = purchasedPro
        self.trialDays = trialDays
    }

    private enum CodingKeys: String, CodingKey {
        case firstOpen, proStartedAt, trialClaimedAt, purchasedPro, trialDays
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        firstOpen = try values.decode(Date.self, forKey: .firstOpen)
        proStartedAt = try values.decodeIfPresent(Date.self, forKey: .proStartedAt)
        trialClaimedAt = try values.decodeIfPresent(Date.self, forKey: .trialClaimedAt)
        purchasedPro = try values.decodeIfPresent(Bool.self, forKey: .purchasedPro) ?? false
        trialDays = try values.decodeIfPresent(Int.self, forKey: .trialDays) ?? Self.legacyTrialDays
    }

    var trialStart: Date {
        let localStart = proStartedAt ?? firstOpen
        return min(localStart, trialClaimedAt ?? localStart)
    }

    var trialEnd: Date { trialStart.addingTimeInterval(Double(trialDays) * 86_400) }
    func remainingDays(at date: Date) -> Int {
        guard trialDays > 0, date < trialEnd else { return 0 }
        return Int(ceil(min(Double(trialDays), trialEnd.timeIntervalSince(date) / 86_400)))
    }
    func hasPro(at date: Date, free: Bool = Launch.isFree) -> Bool {
        free || purchasedPro || (trialDays > 0 && date >= trialStart && date < trialEnd)
    }
    mutating func restoreLegacyTrial(at date: Date) {
        trialClaimedAt = min(trialClaimedAt ?? date, date)
        trialDays = Self.legacyTrialDays
    }
    func canAddContact(total: Int, at date: Date) -> Bool { total < 1 || hasPro(at: date) }
    func canAddTrip(total: Int, at date: Date) -> Bool { total < 1 || hasPro(at: date) }
}

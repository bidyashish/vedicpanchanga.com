import Foundation

/// One period at any of the five Vimshottari levels.
struct DashaNode: Identifiable, Hashable {
    var lord: String
    var start: Date
    var end: Date
    /// 1 = Mahadasha ... 5 = Prana.
    var level: Int

    var id: String { "\(level)-\(lord)-\(Int(start.timeIntervalSince1970))" }
    var years: Double { end.timeIntervalSince(start) / DashaMath.yearSeconds }
    func contains(_ at: Date) -> Bool { start <= at && at < end }
}

enum DashaStatus { case completed, running, current, next, upcoming }

/// Port of frontend/src/lib/dasha.ts. Levels 1 and 2 come from the backend
/// (`dasha_antar`); levels 3 to 5 subdivide the parent in proportion to each
/// lord's share of the 120-year cycle, starting from the parent's own lord.
enum DashaMath {
    static let yearSeconds = 365.25 * 86400
    static let sequence = ["Ketu", "Venus", "Sun", "Moon", "Mars", "Rahu", "Jupiter", "Saturn", "Mercury"]
    static let lordYears: [String: Double] = [
        "Ketu": 7, "Venus": 20, "Sun": 6, "Moon": 10, "Mars": 7, "Rahu": 18, "Jupiter": 16, "Saturn": 19, "Mercury": 17,
    ]

    static func mahadashas(_ chart: ChartData) -> [DashaNode] {
        if let antar = chart.dashaAntar, !antar.isEmpty {
            return antar.compactMap { node($0.lord, $0.start, $0.end, 1) }
        }
        return chart.dasha.compactMap { node($0.lord, $0.start, $0.end, 1) }
    }

    private static func node(_ lord: String, _ start: String, _ end: String, _ level: Int) -> DashaNode? {
        guard let s = VPDate.parse(start), let e = VPDate.parse(end) else { return nil }
        return DashaNode(lord: lord, start: s, end: e, level: level)
    }

    static func children(of parent: DashaNode, chart: ChartData) -> [DashaNode] {
        guard parent.level < 5 else { return [] }
        if parent.level == 1,
           let maha = chart.dashaAntar?.first(where: { $0.lord == parent.lord && VPDate.parse($0.start) == parent.start }) {
            let nodes = maha.antardashas.compactMap { node($0.lord, $0.start, $0.end, 2) }
            if !nodes.isEmpty { return nodes }
        }
        return subdivide(parent)
    }

    static func subdivide(_ parent: DashaNode) -> [DashaNode] {
        guard let first = sequence.firstIndex(of: parent.lord) else { return [] }
        let span = parent.end.timeIntervalSince(parent.start)
        var cursor = parent.start
        var out: [DashaNode] = []
        for i in 0..<sequence.count {
            let lord = sequence[(first + i) % sequence.count]
            let length = span * (lordYears[lord] ?? 0) / 120
            // The last child ends exactly where the parent does.
            let end = i == sequence.count - 1 ? parent.end : cursor.addingTimeInterval(length)
            out.append(DashaNode(lord: lord, start: cursor, end: end, level: parent.level + 1))
            cursor = end
        }
        return out
    }

    /// The running period at each level for a moment; empty outside the cycle.
    static func path(at: Date, chart: ChartData) -> [DashaNode] {
        var out: [DashaNode] = []
        var siblings = mahadashas(chart)
        while let hit = siblings.first(where: { $0.contains(at) }) {
            out.append(hit)
            if hit.level == 5 { break }
            siblings = children(of: hit, chart: chart)
        }
        return out
    }

    static func status(of node: DashaNode, among siblings: [DashaNode], at: Date) -> DashaStatus {
        if node.end <= at { return .completed }
        if node.contains(at) { return node.level == 5 ? .current : .running }
        if let running = siblings.firstIndex(where: { $0.contains(at) }),
           siblings.indices.contains(running + 1), siblings[running + 1].id == node.id { return .next }
        return .upcoming
    }

    struct Parts: Equatable { var years = 0, months = 0, days = 0, hours = 0, minutes = 0 }

    static func durationParts(_ years: Double) -> Parts {
        guard years.isFinite, years > 0 else { return Parts() }
        let totalDays = years * 365.25
        if totalDays < 1 {
            let minutes = max(1, Int((totalDays * 24 * 60).rounded()))
            return Parts(hours: minutes / 60, minutes: minutes % 60)
        }
        if totalDays < 3 {
            let hours = Int((totalDays * 24).rounded())
            return Parts(days: hours / 24, hours: hours % 24)
        }
        let totalMonths = (years * 12 * 30).rounded() / 30
        let whole = Int(totalMonths / 12)
        let rem = totalMonths - Double(whole) * 12
        let months = Int(rem)
        return Parts(years: whole, months: months, days: Int(((rem - Double(months)) * 30).rounded()))
    }
}

extension I18n {
    /// "2Y 3M 12D" using the translated unit suffixes.
    func dashaDuration(_ years: Double) -> String {
        let p = DashaMath.durationParts(years)
        let pieces: [(Int, String)] = [
            (p.years, "dasha_dur_y"), (p.months, "dasha_dur_mo"), (p.days, "dasha_dur_d"),
            (p.hours, "dasha_dur_h"), (p.minutes, "dasha_dur_min"),
        ]
        let text = pieces.filter { $0.0 > 0 }.map { t($0.1, $0.0) }.joined(separator: " ")
        return text.isEmpty ? "-" : text
    }
}

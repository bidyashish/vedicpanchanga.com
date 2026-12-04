import SwiftUI

enum ChartStyle: String, CaseIterable, Identifiable {
    case north, south, west
    var id: String { rawValue }
    var titleKey: String {
        switch self {
        case .north: "north_indian"
        case .south: "south_indian"
        case .west: "western"
        }
    }
}

/// What a chart needs beyond the house map.
struct ChartDecor {
    var degrees: [String: Double] = [:]
    /// Planet code -> "R", "C" or "R,C".
    var status: [String: String] = [:]
    var showDegrees = false
    var hideOuter = false

    static let outer: Set<String> = ["Ur", "Ne", "Pl"]

    func visible(_ planets: [String]) -> [String] {
        hideOuter ? planets.filter { !Self.outer.contains($0) } : planets
    }

    static func from(_ planets: [Planet], ascendant: Planet?, showDegrees: Bool, hideOuter: Bool) -> ChartDecor {
        var decor = ChartDecor(showDegrees: showDegrees, hideOuter: hideOuter)
        for p in planets + (ascendant.map { [$0] } ?? []) {
            decor.degrees[p.abbr] = p.degreeInSign
            let tags = [p.retrograde ? "R" : nil, p.combust == true ? "C" : nil].compactMap { $0 }
            if !tags.isEmpty { decor.status[p.abbr] = tags.joined(separator: ",") }
        }
        return decor
    }
}

private func degreeLabel(_ deg: Double) -> String {
    let d = Int(deg), m = Int((deg - Double(d)) * 60)
    return String(format: "%02d°%02d'", d, m)
}

/// The planets of one house, wrapped into short rows.
private struct PlanetCluster: View {
    @Environment(I18n.self) private var i18n
    var planets: [String]
    var decor: ChartDecor
    var sign: Int
    var scale: CGFloat
    var perRow: Int
    var onSelect: ((String) -> Void)?

    private var ordered: [String] {
        guard !decor.degrees.isEmpty else { return planets }
        let descending = sign >= 7
        return planets.sorted {
            let a = decor.degrees[$0] ?? 99, b = decor.degrees[$1] ?? 99
            return descending ? a > b : a < b
        }
    }

    var body: some View {
        let items = ordered
        let columns = decor.showDegrees ? 1 : perRow
        let font = max(9, (items.count > 4 ? 15 : 18) * scale)
        VStack(spacing: 1) {
            ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { start in
                HStack(spacing: 5 * scale) {
                    ForEach(items[start..<min(start + columns, items.count)], id: \.self) { code in
                        label(code, font)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func label(_ code: String, _ font: CGFloat) -> some View {
        let status = decor.status[code].map { " \($0)" } ?? ""
        let degree = decor.showDegrees ? (decor.degrees[code].map { " " + degreeLabel($0) } ?? "") : ""
        let text = Text("\(Text(i18n.abbr(code)).font(.system(size: font, weight: .semibold)))\(Text(status).font(.system(size: font * 0.6)))\(Text(degree).font(.system(size: font * 0.68).monospacedDigit()))")
            .foregroundStyle(Color.planet(code))
            .lineLimit(1)
            .fixedSize()
        if let onSelect {
            Button { onSelect(code) } label: { text }
                .buttonStyle(.plain)
                .accessibilityLabel(i18n.planet(Planets.nameByAbbr[code] ?? code))
        } else {
            text
        }
    }
}

/// North Indian diamond chart. Houses are fixed (1 at top centre, running
/// anti-clockwise); the sign number in each house rotates with the lagna.
struct NorthIndianChart: View {
    @Environment(I18n.self) private var i18n
    var houses: HouseMap
    var ascSign: Int
    var decor = ChartDecor()
    var highlight: Set<Int> = []
    var onSelect: ((String) -> Void)?

    private static let centroids: [CGPoint] = [
        .init(x: 250, y: 125), .init(x: 125, y: 65), .init(x: 65, y: 125), .init(x: 125, y: 250),
        .init(x: 65, y: 375), .init(x: 125, y: 435), .init(x: 250, y: 375), .init(x: 375, y: 435),
        .init(x: 435, y: 375), .init(x: 375, y: 250), .init(x: 435, y: 125), .init(x: 375, y: 65),
    ]
    private static let signSpots: [CGPoint] = [
        .init(x: 250, y: 222), .init(x: 125, y: 104), .init(x: 104, y: 125), .init(x: 222, y: 250),
        .init(x: 104, y: 375), .init(x: 125, y: 396), .init(x: 250, y: 278), .init(x: 375, y: 396),
        .init(x: 396, y: 375), .init(x: 278, y: 250), .init(x: 396, y: 125), .init(x: 375, y: 104),
    ]
    private static let polygons: [[CGPoint]] = {
        let p = { (x: CGFloat, y: CGFloat) in CGPoint(x: x, y: y) }
        return [
            [p(250, 0), p(375, 125), p(250, 250), p(125, 125)], [p(0, 0), p(250, 0), p(125, 125)],
            [p(0, 0), p(125, 125), p(0, 250)], [p(0, 250), p(125, 125), p(250, 250), p(125, 375)],
            [p(0, 250), p(125, 375), p(0, 500)], [p(0, 500), p(125, 375), p(250, 500)],
            [p(250, 500), p(125, 375), p(250, 250), p(375, 375)], [p(250, 500), p(375, 375), p(500, 500)],
            [p(500, 500), p(375, 375), p(500, 250)], [p(500, 250), p(375, 375), p(250, 250), p(375, 125)],
            [p(500, 250), p(375, 125), p(500, 0)], [p(500, 0), p(375, 125), p(250, 0)],
        ]
    }()

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let k = side / 500
            ZStack {
                ForEach(Array(highlight), id: \.self) { house in
                    if (1...12).contains(house) {
                        Path { path in
                            path.addLines(Self.polygons[house - 1].map { CGPoint(x: $0.x * k, y: $0.y * k) })
                            path.closeSubpath()
                        }
                        .fill(Color.vpPrimary.opacity(0.14))
                    }
                }
                Path { path in
                    path.addRect(CGRect(x: 0, y: 0, width: side, height: side))
                    path.move(to: .zero); path.addLine(to: CGPoint(x: side, y: side))
                    path.move(to: CGPoint(x: side, y: 0)); path.addLine(to: CGPoint(x: 0, y: side))
                    path.addLines([CGPoint(x: side / 2, y: 0), CGPoint(x: side, y: side / 2), CGPoint(x: side / 2, y: side),
                                   CGPoint(x: 0, y: side / 2), CGPoint(x: side / 2, y: 0)])
                }
                .stroke(Color.vpAmber.opacity(0.8), lineWidth: 1.2)
                ForEach(1...12, id: \.self) { house in
                    let sign = (ascSign - 1 + house - 1) % 12 + 1
                    let spot = Self.signSpots[house - 1], centre = Self.centroids[house - 1]
                    Text(String(sign))
                        .font(.system(size: max(8, 13 * k), weight: .medium).monospacedDigit())
                        .foregroundStyle(house == 1 ? Color.vpPrimary : .secondary)
                        .position(x: spot.x * k, y: spot.y * k)
                        .accessibilityHidden(true)
                    PlanetCluster(planets: decor.visible(houses[String(house)] ?? []), decor: decor, sign: sign, scale: k,
                                  perRow: [1, 4, 7, 10].contains(house) ? 3 : 2, onSelect: onSelect)
                        .position(x: centre.x * k, y: centre.y * k)
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        // The chart is a diagram: keep house order fixed in right-to-left languages.
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// South Indian chart. Signs are fixed (Pisces top-left, clockwise); the
/// lagna cell is marked and houses count from it.
struct SouthIndianChart: View {
    @Environment(I18n.self) private var i18n
    var houses: HouseMap
    var ascSign: Int
    var title: String?
    var decor = ChartDecor()
    var onSelect: ((String) -> Void)?

    /// (column, row) of each sign, Aries first.
    private static let cells: [(Int, Int)] = [
        (1, 0), (2, 0), (3, 0), (3, 1), (3, 2), (3, 3), (2, 3), (1, 3), (0, 3), (0, 2), (0, 1), (0, 0),
    ]

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / 4, k = side / 500
            ZStack {
                Path { path in
                    path.addRect(CGRect(x: 0, y: 0, width: side, height: side))
                    path.addRect(CGRect(x: cell, y: cell, width: 2 * cell, height: 2 * cell))
                    for i in [1, 3] {
                        path.move(to: CGPoint(x: CGFloat(i) * cell, y: 0)); path.addLine(to: CGPoint(x: CGFloat(i) * cell, y: side))
                        path.move(to: CGPoint(x: 0, y: CGFloat(i) * cell)); path.addLine(to: CGPoint(x: side, y: CGFloat(i) * cell))
                    }
                    path.move(to: CGPoint(x: 2 * cell, y: 0)); path.addLine(to: CGPoint(x: 2 * cell, y: cell))
                    path.move(to: CGPoint(x: 2 * cell, y: 3 * cell)); path.addLine(to: CGPoint(x: 2 * cell, y: side))
                    path.move(to: CGPoint(x: 0, y: 2 * cell)); path.addLine(to: CGPoint(x: cell, y: 2 * cell))
                    path.move(to: CGPoint(x: 3 * cell, y: 2 * cell)); path.addLine(to: CGPoint(x: side, y: 2 * cell))
                }
                .stroke(Color.vpAmber.opacity(0.8), lineWidth: 1.2)
                if let title {
                    Text(title).font(.system(size: max(10, 16 * k), weight: .semibold)).foregroundStyle(Color.vpPrimary)
                        .multilineTextAlignment(.center).frame(width: 2 * cell - 12)
                        .position(x: side / 2, y: side / 2)
                }
                ForEach(1...12, id: \.self) { sign in
                    let (col, row) = Self.cells[sign - 1]
                    let house = (sign - ascSign + 12) % 12 + 1
                    let origin = CGPoint(x: CGFloat(col) * cell, y: CGFloat(row) * cell)
                    if house == 1 {
                        Path { path in
                            path.move(to: CGPoint(x: origin.x, y: origin.y + cell * 0.28))
                            path.addLine(to: CGPoint(x: origin.x + cell * 0.28, y: origin.y))
                        }
                        .stroke(Color.vpPrimary, lineWidth: 1.5)
                    }
                    Text(i18n.signShort(sign))
                        .font(.system(size: max(7, 10.5 * k)))
                        .foregroundStyle(house == 1 ? Color.vpPrimary : .secondary)
                        .position(x: origin.x + cell - 15 * k - 4, y: origin.y + 11 * k + 2)
                        .accessibilityHidden(true)
                    PlanetCluster(planets: decor.visible(houses[String(house)] ?? []), decor: decor, sign: sign, scale: k * 0.92,
                                  perRow: 2, onSelect: onSelect)
                        .position(x: origin.x + cell / 2, y: origin.y + cell / 2 + 5 * k)
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// Western-style wheel: zodiac ring with planets at their sidereal longitude,
/// ascendant on the left horizon, longitudes increasing anti-clockwise.
struct WesternChart: View {
    @Environment(I18n.self) private var i18n
    var planets: [Planet]
    var ascendant: Planet
    var onSelect: ((String) -> Void)?

    private struct Spot: Identifiable { var planet: Planet; var shown: Double; var id: String { planet.abbr } }

    /// Planet label angles, nudged apart so neighbours do not overlap.
    private var spots: [Spot] {
        var out = planets.sorted { $0.longitude < $1.longitude }.map { Spot(planet: $0, shown: $0.longitude) }
        let gap = 9.0
        for _ in 0..<4 {
            for i in out.indices.dropFirst() where out[i].shown - out[i - 1].shown < gap {
                out[i].shown = out[i - 1].shown + gap
            }
        }
        return out
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let c = CGPoint(x: side / 2, y: side / 2)
            let rOuter = side * 0.48, rSign = side * 0.40, rPlanet = side * 0.31, rInner = side * 0.2
            // Screen angle for a longitude: the ascendant sits at 180 degrees (left).
            let point = { (lon: Double, r: CGFloat) -> CGPoint in
                let a = (180 - (lon - ascendant.longitude)) * .pi / 180
                return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
            }
            ZStack {
                Path { path in
                    for r in [rOuter, rSign, rInner] {
                        path.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
                    }
                    for i in 0..<12 {
                        path.move(to: point(Double(i) * 30, rSign)); path.addLine(to: point(Double(i) * 30, rOuter))
                    }
                    for i in 0..<72 {
                        path.move(to: point(Double(i) * 5, rSign)); path.addLine(to: point(Double(i) * 5, rSign - (i % 2 == 0 ? 5 : 3)))
                    }
                }
                .stroke(Color.vpAmber.opacity(0.8), lineWidth: 1)
                Path { path in
                    path.move(to: point(ascendant.longitude, rOuter)); path.addLine(to: point(ascendant.longitude + 180, rOuter))
                }
                .stroke(Color.vpPrimary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                ForEach(0..<12, id: \.self) { i in
                    Text(i18n.signShort(i + 1))
                        .font(.system(size: max(8, side * 0.032), weight: .medium))
                        .foregroundStyle(i + 1 == ascendant.signId ? Color.vpPrimary : .secondary)
                        .position(point(Double(i) * 30 + 15, (rOuter + rSign) / 2))
                }
                Text(i18n.abbr("As")).font(.system(size: max(9, side * 0.035), weight: .bold)).foregroundStyle(Color.vpPrimary)
                    .position(point(ascendant.longitude, rInner * 0.6))
                ForEach(spots) { spot in
                    Path { path in
                        path.move(to: point(spot.planet.longitude, rSign)); path.addLine(to: point(spot.shown, rPlanet + side * 0.045))
                    }
                    .stroke(Color.planet(spot.planet.abbr).opacity(0.5), lineWidth: 0.8)
                    Button { onSelect?(spot.planet.abbr) } label: {
                        Text(i18n.abbr(spot.planet.abbr) + (spot.planet.retrograde ? "ᴿ" : ""))
                            .font(.system(size: max(10, side * 0.042), weight: .semibold))
                            .foregroundStyle(Color.planet(spot.planet.abbr))
                            .fixedSize()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(i18n.planet(spot.planet.name))
                    .position(point(spot.shown, rPlanet))
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// North or South chart for a house map (used for the vargas and Jaimini charts).
struct HouseChart: View {
    var style: ChartStyle
    var houses: HouseMap
    var ascSign: Int
    var title: String?
    var decor = ChartDecor()
    var highlight: Set<Int> = []
    var onSelect: ((String) -> Void)?

    var body: some View {
        if style == .south {
            SouthIndianChart(houses: houses, ascSign: ascSign, title: title, decor: decor, onSelect: onSelect)
        } else {
            NorthIndianChart(houses: houses, ascSign: ascSign, decor: decor, highlight: highlight, onSelect: onSelect)
        }
    }
}

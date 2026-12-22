import SwiftUI

/// Shared display context for one panchang day.
struct DayContext {
    var tz: TimeZone
    /// The panchang's calendar day; times on another day get a date suffix.
    var day: String
    var now: Date
    var locale: Locale

    func time(_ iso: String?) -> String { VPDate.time(iso, tz, day: day, locale: locale) }
    func range(_ start: String?, _ end: String?) -> String { VPDate.range(start, end, tz, day: day, locale: locale) }
    func isNow(_ start: String?, _ end: String?) -> Bool { VPDate.contains(start, end, now) }
}

/// Small "now" marker for the window that contains the current moment.
struct NowBadge: View {
    @Environment(I18n.self) private var i18n
    var body: some View { Pill(text: i18n.t("live_badge"), tint: .vpSuccess) }
}

/// A named time window with a coloured leading bar ("Rahu Kalam 10:30 - 12:00").
struct TimeBand: View {
    var title: String
    var window: TimeWindow?
    var tint: Color
    var desc: String?
    var emptyText: String?
    var ctx: DayContext

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 2).fill(tint).frame(width: 4)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title).font(.subheadline.weight(.semibold))
                    if let window, ctx.isNow(window.start, window.end) { NowBadge() }
                }
                if let window {
                    Text(ctx.range(window.start, window.end)).font(.callout.monospacedDigit())
                } else {
                    Text(emptyText ?? "-").font(.callout).foregroundStyle(.secondary)
                }
                if let desc { Text(desc).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// Tithi / nakshatra / yoga / karana runs of the day, each "upto HH:MM".
struct TransitList: View {
    @Environment(I18n.self) private var i18n
    var title: String
    var items: [TransitItem]
    var tint: Color
    var ctx: DayContext
    var label: (TransitItem) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(tint).textCase(.uppercase)
            ForEach(items) { item in
                let end = item.endsAt ?? item.end
                // A start-to-end range is too wide to share a line with the name.
                let layout = item.startsAt == nil
                    ? AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                    : AnyLayout(VStackLayout(alignment: .leading, spacing: 1))
                layout {
                    Text(label(item)).font(.body.weight(.medium))
                    if item.startsAt == nil { Spacer(minLength: 8) }
                    Text(item.startsAt.map { "\(ctx.time($0)) \(i18n.arrow) \(ctx.time(end))" } ?? i18n.t("upto", ctx.time(end)))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Day and night tables for Hora and Gowri: name, time range, verdict.
struct SegmentTable: View {
    @Environment(I18n.self) private var i18n
    var title: String
    var segments: [LabelledSegment]
    var ctx: DayContext
    var name: (String) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                .padding(.bottom, 6)
            ForEach(segments) { segment in
                let current = ctx.isNow(segment.start, segment.end)
                HStack {
                    Circle().fill(segment.auspicious ? Color.vpSuccess : Color.vpDanger).frame(width: 8, height: 8)
                        .accessibilityLabel(i18n.t(segment.auspicious ? "label_auspicious" : "label_inauspicious"))
                    Text(name(segment.name)).fontWeight(current ? .bold : .medium)
                    if current { NowBadge() }
                    Spacer(minLength: 8)
                    Text("\(VPDate.time(segment.start, ctx.tz)) - \(VPDate.time(segment.end, ctx.tz))")
                        .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                }
                .font(.subheadline)
                .padding(.vertical, 7)
                .accessibilityElement(children: .combine)
                if segment.id != segments.last?.id { Divider() }
            }
        }
    }
}

/// Wrapping row of small tags.
struct TagCloud: View {
    var items: [String]
    var tint: Color = .vpSuccess

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(items, id: \.self) { Pill(text: $0, tint: tint) }
        }
    }
}

/// Minimal left-to-right wrapping layout (follows the layout direction).
nonisolated struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, point) in zip(subviews, arrange(subviews, width: bounds.width).points) {
            subview.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (points, CGSize(width: maxX, height: y + rowHeight))
    }
}

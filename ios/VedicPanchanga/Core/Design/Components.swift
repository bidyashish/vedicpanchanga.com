import SwiftUI

/// What a screen is showing while it talks to the backend.
enum Loadable<Value> {
    case idle
    case loading
    case loaded(Value)
    case failed(APIError)

    var value: Value? { if case .loaded(let v) = self { v } else { nil } }
    var isLoading: Bool { if case .loading = self { true } else { false } }
}

extension Loadable {
    /// Runs `work`, mapping its outcome onto a Loadable. A cancelled load
    /// (the view went away or the inputs changed) returns nil: keep the old state.
    static func run(_ work: () async throws -> Value) async -> Loadable<Value>? {
        do { return .loaded(try await work()) }
        catch is CancellationError { return nil }
        catch let e as APIError { return .failed(e) }
        catch { return .failed(APIError(status: 0, code: "decode")) }
    }
}

/// Grouped card used for every content block.
struct Card<Content: View>: View {
    var title: String?
    var systemImage: String?
    var tint: Color = .vpPrimary
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                Label {
                    Text(title).font(.headline)
                } icon: {
                    if let systemImage { Image(systemName: systemImage).foregroundStyle(tint) }
                }
                .labelStyle(.titleAndIcon)
                .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}

/// "Label ........ value" row inside a card.
struct InfoRow: View {
    var label: String
    var value: String
    var detail: String?
    var tint: Color?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(value).fontWeight(.medium).foregroundStyle(tint ?? .primary)
                if let detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

/// Small rounded tag ("Auspicious", "Retrograde").
struct Pill: View {
    var text: String
    var tint: Color = .vpPrimary

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .foregroundStyle(tint)
            .background(tint.opacity(0.14), in: .capsule)
    }
}

/// Loading / error / content switch shared by every screen.
struct LoadableView<Value, Content: View>: View {
    @Environment(I18n.self) private var i18n
    var state: Loadable<Value>
    var retry: () -> Void
    @ViewBuilder var content: (Value) -> Content

    var body: some View {
        switch state {
        case .idle, .loading:
            ProgressView(i18n.t("loading"))
                .frame(maxWidth: .infinity, minHeight: 240)
        case .failed(let error):
            ContentUnavailableView {
                Label(i18n.t(Self.title(error)), systemImage: error.status == 0 ? "wifi.slash" : "exclamationmark.triangle")
            } description: {
                Text(Self.message(error).map { i18n.t($0) } ?? error.code)
            } actions: {
                Button(action: retry) { Label(i18n.t("app_retry"), systemImage: "arrow.clockwise") }
                    .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, minHeight: 240)
        case .loaded(let value):
            content(value)
        }
    }

    // Transport errors have no strings on the website; these are app strings.
    static func title(_ e: APIError) -> String {
        e.status == 0 && e.code == "network" ? "app_no_connection" : "app_error_title"
    }

    /// String key for the failure, or nil to show the backend's own detail.
    static func message(_ e: APIError) -> String? {
        switch (e.status, e.code) {
        case (0, "network"): "app_error_network"
        case (401, _): "app_error_api_key"
        case (429, _): "app_error_busy"
        default: nil
        }
    }
}

/// Reserved space for a future ad unit. Renders nothing today; when ads are
/// added this is the single place to mount the banner. Never shown to
/// Premium users. Placement follows the website: one unit above the end of a
/// page, never more without asking the owner.
struct AdSlot: View {
    enum Placement { case inContent, footer }
    var placement: Placement
    @Environment(AccountStore.self) private var account

    var body: some View {
        if AdSlot.enabled, !account.isPremium {
            // Mount the ad SDK's banner view here.
            EmptyView()
        }
    }

    /// Flip on once an ad SDK is integrated.
    static let enabled = false
}

extension View {
    /// Standard scrolling page background.
    func pageBackground() -> some View {
        background(Color(.systemGroupedBackground))
    }
}

/// Horizontally scrolling row of capsule buttons for switching sections.
struct ChipBar<ID: Hashable>: View {
    var items: [(id: ID, title: String)]
    @Binding var selection: ID

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(items, id: \.id) { item in
                        let on = item.id == selection
                        Button(item.title) { selection = item.id }
                            .font(.subheadline.weight(on ? .semibold : .regular))
                            .padding(.horizontal, 14).padding(.vertical, 7)
                            .foregroundStyle(on ? Color.white : Color.primary)
                            .background(on ? Color.vpPrimary : Color(.secondarySystemGroupedBackground), in: .capsule)
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                            .id(item.id)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
            .onChange(of: selection) { _, new in withAnimation { proxy.scrollTo(new, anchor: .center) } }
        }
        .background(.bar)
    }
}

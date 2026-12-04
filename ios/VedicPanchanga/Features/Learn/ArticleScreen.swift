import SwiftUI

/// A /learn/* article. The layouts are read off the website's article pages by
/// `ios/scripts/gen-i18n.mjs`; the text itself comes from the shared strings.
struct Article: Decodable, Identifiable {
    struct Link: Decodable { var label: String; var href: String }
    struct Block: Decodable {
        var kind: String
        var key: String?
        var links: [Link]?
    }
    var slug: String
    var title: String
    var intro: String
    var blocks: [Block]
    var id: String { slug }
}

enum Articles {
    /// Menu order of the website's Learn menu.
    private static let order = ["kundali", "planets", "panchang", "dasha", "nakshatras", "rashi", "vargas"]

    static let all: [Article] = {
        guard let url = Bundle.main.url(forResource: "articles", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Article].self, from: data) else { return [] }
        return list.sorted { (order.firstIndex(of: $0.slug) ?? 99) < (order.firstIndex(of: $1.slug) ?? 99) }
    }()

    static func find(_ slug: String) -> Article? { all.first { $0.slug == slug } }
}

struct ArticleScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(AppRouter.self) private var router
    let slug: String
    @State private var pushed: MoreScreen.Route?

    private static let guide: [(abbr: String, key: String, name: String)] = [
        ("Su", "su", "Sun"), ("Mo", "mo", "Moon"), ("Ma", "ma", "Mars"), ("Me", "me", "Mercury"), ("Ju", "ju", "Jupiter"),
        ("Ve", "ve", "Venus"), ("Sa", "sa", "Saturn"), ("Ra", "ra", "Rahu"), ("Ke", "ke", "Ketu"),
    ]

    var body: some View {
        ScrollView {
            if let article = Articles.find(slug) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(i18n.t(article.title)).font(.title.bold())
                    Text(i18n.t(article.intro)).font(.title3).foregroundStyle(.secondary)
                    ForEach(Array(numbered(article.blocks).enumerated()), id: \.offset) { _, item in
                        block(item.block, number: item.number)
                    }
                    AdSlot(placement: .footer)
                }
                .frame(maxWidth: 700, alignment: .leading)
                .padding(20)
                .frame(maxWidth: .infinity)
            }
        }
        .pageBackground()
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $pushed) { $0.screen }
        // Article links are the website's paths: open them inside the app.
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "vp" else { return .systemAction }
            let path = url.path
            if path.hasPrefix("/learn/") { pushed = .article(String(path.dropFirst(7))) }
            else if path == "/muhurta" { pushed = .muhurta }
            else if path == "/transits" { pushed = .transits }
            else if path == "/frequency" { pushed = .frequency }
            else if let tab = AppRouter.tab(forPath: path) { router.tab = tab }
            return .handled
        })
    }

    /// Numbers consecutive "number" blocks 1, 2, 3 ...
    private func numbered(_ blocks: [Article.Block]) -> [(block: Article.Block, number: Int)] {
        var n = 0
        return blocks.map { block in
            n = block.kind == "number" ? n + 1 : 0
            return (block, n)
        }
    }

    private func text(_ block: Article.Block) -> AttributedString {
        var template = i18n.t(block.key ?? "")
        guard let links = block.links, !links.isEmpty else { return AttributedString(template) }
        // Escape markdown in the sentence, then drop the links into the {n} slots.
        for ch in ["\\", "*", "_", "[", "]", "`"] { template = template.replacingOccurrences(of: ch, with: "\\" + ch) }
        for (i, link) in links.enumerated() {
            template = template.replacingOccurrences(of: "{\(i)}", with: "[\(i18n.t(link.label))](vp://app\(link.href))")
        }
        return (try? AttributedString(markdown: template)) ?? AttributedString(i18n.t(block.key ?? ""))
    }

    @ViewBuilder
    private func block(_ block: Article.Block, number: Int) -> some View {
        switch block.kind {
        case "heading":
            Text(i18n.t(block.key ?? "")).font(.title2.weight(.semibold)).padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
        case "bold":
            Text(i18n.t(block.key ?? "")).font(.headline).padding(.top, 4)
        case "bullet", "number":
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(block.kind == "bullet" ? "•" : "\(number).").foregroundStyle(Color.vpPrimary).monospacedDigit()
                Text(text(block))
            }
        case "planetGuide":
            ForEach(Self.guide, id: \.abbr) { planet in
                HStack(alignment: .top, spacing: 12) {
                    Text(Planets.glyph[planet.abbr] ?? "")
                        .font(.title2).foregroundStyle(Color.planet(planet.abbr))
                        .frame(width: 42, height: 42)
                        .background(Color.planet(planet.abbr).opacity(0.14), in: .circle)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(i18n.planet(planet.name)).font(.headline).foregroundStyle(Color.planet(planet.abbr))
                        Text(i18n.t("pg_\(planet.key)_sig")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Text(i18n.t("pg_\(planet.key)_body"))
                    }
                }
            }
        default:
            Text(text(block))
        }
    }
}

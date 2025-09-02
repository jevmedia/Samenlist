import Foundation

struct ProductSuggestion: Hashable {
    let name: String
    let category: String?
    let count: Int
}

final class SuggestionStore {

    static let shared = SuggestionStore()

    private let countsKey = "suggestion_counts"        // [String: Int] op basis van normalized name
    private let displayKey = "suggestion_display"      // [String: String] normalized -> originele weergavenaam
    private let mapKey = "name_to_category"            // [String: String] normalized -> category

    private let defaults = UserDefaults.standard

    // Eenvoudige normalizer
    private func normalize(_ s: String) -> String {
        s.folding(options: .diacriticInsensitive, locale: .current)
         .lowercased()
         .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Opslaan of bijwerken van een gebruik
    func recordUse(name: String, category: String?) {
        let norm = normalize(name)
        guard !norm.isEmpty else { return }

        var counts = (defaults.dictionary(forKey: countsKey) as? [String: Int]) ?? [:]
        var display = (defaults.dictionary(forKey: displayKey) as? [String: String]) ?? [:]
        var mapping = (defaults.dictionary(forKey: mapKey) as? [String: String]) ?? [:]

        counts[norm, default: 0] += 1
        display[norm] = name
        if let cat = category, !cat.isEmpty {
            mapping[norm] = cat
        }

        defaults.set(counts, forKey: countsKey)
        defaults.set(display, forKey: displayKey)
        defaults.set(mapping, forKey: mapKey)
    }

    // Bepaal bekende categorie van een naam, als we die eerder zagen
    func categoryForName(_ name: String) -> String? {
        let norm = normalize(name)
        let mapping = (defaults.dictionary(forKey: mapKey) as? [String: String]) ?? [:]
        return mapping[norm]
    }

    // Haal top suggesties op, optioneel gefilterd op een zoekterm
    func topSuggestions(limit: Int, query: String = "") -> [ProductSuggestion] {
        let counts = (defaults.dictionary(forKey: countsKey) as? [String: Int]) ?? [:]
        let display = (defaults.dictionary(forKey: displayKey) as? [String: String]) ?? [:]
        let mapping = (defaults.dictionary(forKey: mapKey) as? [String: String]) ?? [:]

        let q = normalize(query)
        let filtered: [(norm: String, count: Int)] = counts.compactMap { (k, v) in
            if v <= 0 { return nil }
            if q.isEmpty { return (k, v) }
            // filter: zit de query in de displaynaam
            let show = display[k] ?? k
            if show.lowercased().contains(q) { return (k, v) }
            return nil
        }

        let sorted = filtered.sorted { a, b in
            if a.count != b.count { return a.count > b.count }
            // bij gelijke count sorteer op naam
            let da = (display[a.norm] ?? a.norm).lowercased()
            let db = (display[b.norm] ?? b.norm).lowercased()
            return da < db
        }

        let take = sorted.prefix(max(1, limit))
        return take.map { pair in
            let name = display[pair.norm] ?? pair.norm
            let cat = mapping[pair.norm]
            return ProductSuggestion(name: name, category: cat, count: pair.count)
        }
    }

    func clearAll() {
        defaults.removeObject(forKey: countsKey)
        defaults.removeObject(forKey: displayKey)
        defaults.removeObject(forKey: mapKey)
    }
}


import Foundation

@main
enum ReflectionBenchmark {
    struct Example: Decodable {
        let text: String
        let labels: Set<ReflectionTheme>
    }

    static func main() throws {
        let url = URL(fileURLWithPath: "research/reflection_synthetic.json")
        let examples = try JSONDecoder().decode([Example].self, from: Data(contentsOf: url))
        let evaluated = examples.map { ($0.labels, Set(ReflectionTheme.classify($0.text).map(\.theme))) }
        var matrix: [[String: Any]] = []
        for theme in ReflectionTheme.allCases where theme != .uncertain {
            let tp = evaluated.filter { $0.0.contains(theme) && $0.1.contains(theme) }.count
            let fp = evaluated.filter { !$0.0.contains(theme) && $0.1.contains(theme) }.count
            let fn = evaluated.filter { $0.0.contains(theme) && !$0.1.contains(theme) }.count
            matrix.append(["theme": theme.rawValue, "true_positive": tp, "false_positive": fp, "false_negative": fn,
                           "true_negative": examples.count - tp - fp - fn,
                           "precision": ratio(tp, tp + fp), "recall": ratio(tp, tp + fn),
                           "f1": ratio(2 * tp, 2 * tp + fp + fn)])
        }
        let result: [String: Any] = ["source": "synthetic examples only", "examples": examples.count,
                                     "abstentions": evaluated.filter { $0.1.isEmpty }.count, "per_label": matrix]
        let data = try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys])
        print(String(decoding: data, as: UTF8.self))
    }

    private static func ratio(_ numerator: Int, _ denominator: Int) -> Any {
        denominator == 0 ? NSNull() : Double(numerator) / Double(denominator)
    }
}

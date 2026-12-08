import Foundation

@main
enum FocusPerformance {
    static func main() throws {
        let anchor = Date(timeIntervalSince1970: 1_700_000_000)
        var rows: [FocusObservation] = []
        for index in 0..<AdaptiveFocus.historyLimit {
            let date = anchor.addingTimeInterval(Double(index * 3600))
            let input = FocusContext(minutes: 50, energy: 1 + index % 3, difficulty: 1 + index % 3, hour: 8 + index % 10)
            guard let choice = AdaptiveFocus.recommend(input, history: rows, now: date) else { continue }
            rows.append(FocusObservation(id: UUID(), end: date, decision: choice, actual: choice.minutes, followed: true,
                                         hour: input.hour, feedback: FocusFeedback(intention: index.isMultiple(of: 3) ? 0 : 1),
                                         themes: [], interruption: nil, interventionHelpful: nil))
        }
        let now = anchor.addingTimeInterval(1_000_000)
        let repetitions = 1000
        var times: [Double] = []
        var checksum = 0
        for index in 0..<(50 + repetitions) {
            let context = FocusContext(minutes: 60, energy: 1 + index % 3, hour: index % 24)
            let start = DispatchTime.now().uptimeNanoseconds
            checksum += AdaptiveFocus.recommend(context, history: rows, now: now)?.minutes ?? 0
            if index >= 50 { times.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000) }
        }
        times.sort()
        let results: [String: Any] = [
            "source": "synthetic full-size local journal", "method": "Swift native host, swiftc -O, 50 warm-up runs",
            "os": ProcessInfo.processInfo.operatingSystemVersionString, "observations": rows.count,
            "repetitions": repetitions, "median_microseconds": times[times.count / 2],
            "p95_microseconds": times[Int(Double(times.count - 1) * 0.95)],
            "p99_microseconds": times[Int(Double(times.count - 1) * 0.99)],
            "encoded_observation_bytes": try JSONEncoder().encode(rows).count, "recommendation_checksum": checksum
        ]
        let data = try JSONSerialization.data(withJSONObject: results, options: [.sortedKeys, .prettyPrinted])
        print(String(decoding: data, as: UTF8.self))
    }
}

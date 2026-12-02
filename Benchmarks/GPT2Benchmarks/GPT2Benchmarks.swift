import Benchmark
import Foundation
import RustTokenizers
import Tokenizers

private struct Workload {
    let name: String
    let text: String
}

private struct ParityFailure: Error, CustomStringConvertible {
    let description: String
}

let benchmarks: @Sendable () -> Void = {
    let workloads = [
        Workload(name: "short", text: "Hello, world!  Tokenizers can handle emoji 🧪."),
        Workload(name: "long", text: """
            On Tuesday morning, Marta brought a notebook to the railway station. She had time
            for coffee before the 08:42 train, so she checked the weather and wrote a few lines
            about the previous evening. Two platforms were closed, and an announcement sent
            everyone through a side entrance. By the time the train arrived, the rain had stopped.

            Her notes mixed English and Polish: „Zażółć gęślą jaźń”, then a reminder to call
            Łukasz. A teammate had sent a short message in Japanese, 「次の駅で会いましょう」,
            followed by a map pin 📍. She copied the café's name, saved the address, and put her
            phone back in her bag. The station clock was running three minutes slow.

            Later, the team compared a few rows of the data. There were tabs between columns,
            some lines had two spaces after punctuation, and the final record read “café  ☕”.
            They kept the original UTF-8 bytes so the fixture would exercise accents, quotes,
            whitespace, and emoji. The remaining records covered regular prose, timestamps,
            and an inline code sample: let total = items.reduce(0, +).
            """),
    ]

    // Resolve from the package location so the runner can launch from any working directory.
    let fixture = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Fixtures", directoryHint: .isDirectory)

    var state: (swift: any Tokenizers.Tokenizer, rust: RustTokenizer, ids: [[Int]])?
    Benchmark.setup = {
        let swift = try await AutoTokenizer.from(modelFolder: fixture)
        let rust = try RustTokenizer(tokenizerJSON: fixture.appending(path: "tokenizer.json"))
        var inputs: [[Int]] = []
        for workload in workloads {
            let ids = swift.encode(text: workload.text, addSpecialTokens: false)
            let rustIDs = try rust.encode(text: workload.text, addSpecialTokens: false)
            guard !ids.isEmpty, ids == rustIDs else {
                let firstDifference = zip(ids, rustIDs).enumerated().first { $0.element.0 != $0.element.1 }?.offset
                throw ParityFailure(description:
                    "GPT-2 ID mismatch for \(workload.name) (Swift: \(ids.count), Rust: \(rustIDs.count), first difference: \(String(describing: firstDifference)))"
                )
            }
            let swiftText = swift.decode(tokens: ids, skipSpecialTokens: false)
            let rustText = try rust.decode(tokens: ids, skipSpecialTokens: false)
            guard swiftText.utf8.elementsEqual(rustText.utf8) else {
                throw ParityFailure(description: "GPT-2 decoded bytes differ for \(workload.name)")
            }
            inputs.append(ids)
        }
        let expected = [15496, 11, 995, 0]
        let swiftGreeting = swift.encode(text: "Hello, world!", addSpecialTokens: false)
        let rustGreeting = try rust.encode(text: "Hello, world!", addSpecialTokens: false)
        guard swiftGreeting == expected, rustGreeting == expected else {
            throw ParityFailure(description: "GPT-2 token IDs differ from the expected greeting IDs")
        }
        state = (swift, rust, inputs)
    }

    Benchmark.defaultConfiguration = .init(
        metrics: [.wallClock],
        timeUnits: .nanoseconds,
        warmupIterations: 20,
        scalingFactor: .one,
        maxDuration: .seconds(2),
        maxIterations: 300_000
    )

    for (index, workload) in workloads.enumerated() {
        Benchmark("encode/\(workload.name)/swift-transformers") { benchmark in
            let tokenizer = state!.swift
            for _ in benchmark.scaledIterations {
                blackHole(tokenizer.encode(text: workload.text, addSpecialTokens: false))
            }
        }
        Benchmark("encode/\(workload.name)/rust-rc") { benchmark in
            let tokenizer = state!.rust
            for _ in benchmark.scaledIterations {
                blackHole(try tokenizer.encode(text: workload.text, addSpecialTokens: false))
            }
        }
        Benchmark("decode/\(workload.name)/swift-transformers") { benchmark in
            let (tokenizer, _, ids) = state!
            let tokens = ids[index]
            for _ in benchmark.scaledIterations {
                blackHole(tokenizer.decode(tokens: tokens, skipSpecialTokens: false))
            }
        }
        Benchmark("decode/\(workload.name)/rust-rc") { benchmark in
            let (_, tokenizer, ids) = state!
            let tokens = ids[index]
            for _ in benchmark.scaledIterations {
                blackHole(try tokenizer.decode(tokens: tokens, skipSpecialTokens: false))
            }
        }
    }
}

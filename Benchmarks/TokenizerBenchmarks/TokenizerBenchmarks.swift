import Benchmark
import Foundation
import RustTokenizers
import Tokenizers

private struct Workload {
    let name: String
    let text: String
}

private struct FixtureFailure: Error, CustomStringConvertible {
    let description: String
}

private struct TokenizerFixture {
    let name: String
    let greetingIDs: [Int]
    let workloads: [Workload]
}

private let englishWorkloads = [
    Workload(name: "short", text: "Hello, world!  Tokenizers can handle punctuation."),
    Workload(
        name: "long",
        text: """
            On Tuesday morning, Marta brought a notebook to the railway station. She had time
            for coffee before the early train, so she checked the weather and wrote a few
            lines about the previous evening. Two platforms were closed, and an announcement
            sent everyone through a side entrance. By the time the train arrived, the rain
            had stopped.

            Her notes included a reminder to call the laboratory and ask about the delayed
            shipment. A teammate had sent directions to the meeting room, along with a map
            and a list of equipment. She copied the address, saved the message, and put her
            phone back in her bag. The station clock was running three minutes slow.

            Later, the team compared a few rows of the data. There were tabs between columns,
            some lines had two spaces after punctuation, and the final record was incomplete.
            They checked the timestamps and found a duplicate entry. The remaining records
            were ready for the afternoon review.
            """),
]

private let fixtures = [
    TokenizerFixture(
        name: "gpt2",
        greetingIDs: [15496, 11, 995, 0],
        workloads: [
            Workload(name: "short", text: "Hello, world!  Tokenizers can handle emoji 🧪."),
            Workload(
                name: "long",
                text: """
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
    ),
    TokenizerFixture(
        name: "bert",
        greetingIDs: [7592, 1010, 2088, 999],
        workloads: englishWorkloads
    ),
    TokenizerFixture(
        name: "t5",
        greetingIDs: [8774, 6, 296, 55],
        workloads: englishWorkloads
    ),
]

let benchmarks: @Sendable () -> Void = {
    Benchmark.defaultConfiguration = .init(
        metrics: [.wallClock, .mallocCountTotal, .mallocBytesCount],
        timeUnits: .nanoseconds,
        units: [.mallocCountTotal: .count, .mallocBytesCount: .count],
        warmupIterations: 20,
        scalingFactor: .one,
        maxDuration: .seconds(2),
        maxIterations: 300_000
    )

    for fixture in fixtures {
        for workload in fixture.workloads {
            Benchmark("\(fixture.name)/encode/\(workload.name)/swift-transformers") {
                benchmark, tokenizer in
                for _ in benchmark.scaledIterations {
                    blackHole(tokenizer.encode(text: workload.text, addSpecialTokens: false))
                }
            } setup: {
                try await validatedTokenizers(fixture, workload: workload).swift
            }

            Benchmark("\(fixture.name)/encode/\(workload.name)/rust-rc") { benchmark, tokenizer in
                for _ in benchmark.scaledIterations {
                    blackHole(try tokenizer.encode(text: workload.text, addSpecialTokens: false))
                }
            } setup: {
                try await validatedTokenizers(fixture, workload: workload).rust
            }

            Benchmark("\(fixture.name)/decode/\(workload.name)/swift-transformers") {
                benchmark, input in
                let (tokenizer, ids) = input
                for _ in benchmark.scaledIterations {
                    blackHole(tokenizer.decode(tokens: ids, skipSpecialTokens: false))
                }
            } setup: { () async throws -> (any Tokenizers.Tokenizer, [Int]) in
                let input = try await validatedTokenizers(fixture, workload: workload)
                return (input.swift, input.ids)
            }

            Benchmark("\(fixture.name)/decode/\(workload.name)/rust-rc") { benchmark, input in
                let (tokenizer, ids) = input
                for _ in benchmark.scaledIterations {
                    blackHole(try tokenizer.decode(tokens: ids, skipSpecialTokens: false))
                }
            } setup: { () async throws -> (RustTokenizer, [Int]) in
                let input = try await validatedTokenizers(fixture, workload: workload)
                return (input.rust, input.ids)
            }
        }
    }
}

private func validatedTokenizers(_ fixture: TokenizerFixture, workload: Workload) async throws
    -> (swift: any Tokenizers.Tokenizer, rust: RustTokenizer, ids: [Int])
{
    guard
        let tokenizerJSON = Bundle.module.url(
            forResource: "tokenizer", withExtension: "json",
            subdirectory: "Fixtures/\(fixture.name)"
        )
    else {
        throw FixtureFailure(
            description: "The bundled tokenizer.json is missing for \(fixture.name)")
    }

    let swift = try await AutoTokenizer.from(modelFolder: tokenizerJSON.deletingLastPathComponent())
    let rust = try RustTokenizer(tokenizerJSON: tokenizerJSON)

    let swiftGreeting = swift.encode(text: "Hello, world!", addSpecialTokens: false)
    let rustGreeting = try rust.encode(text: "Hello, world!", addSpecialTokens: false)
    guard swiftGreeting == fixture.greetingIDs, rustGreeting == fixture.greetingIDs else {
        throw FixtureFailure(
            description: "\(fixture.name) token IDs differ from the expected greeting IDs")
    }

    let ids = swift.encode(text: workload.text, addSpecialTokens: false)
    let rustIDs = try rust.encode(text: workload.text, addSpecialTokens: false)
    guard !ids.isEmpty, ids == rustIDs else {
        let firstDifference = zip(ids, rustIDs).enumerated().first { $0.element.0 != $0.element.1 }?
            .offset
        let counts = "Swift: \(ids.count), Rust: \(rustIDs.count)"
        throw FixtureFailure(
            description:
                "\(fixture.name) ID mismatch for \(workload.name) (\(counts), first difference: \(String(describing: firstDifference)))"
        )
    }

    let swiftText = swift.decode(tokens: ids, skipSpecialTokens: false)
    let rustText = try rust.decode(tokens: ids, skipSpecialTokens: false)
    guard swiftText.utf8.elementsEqual(rustText.utf8) else {
        throw FixtureFailure(
            description: "\(fixture.name) decoded bytes differ for \(workload.name)")
    }

    return (swift, rust, ids)
}

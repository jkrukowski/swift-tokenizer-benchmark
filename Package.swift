// swift-tools-version: 6.3
import Foundation
import PackageDescription

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()

let package = Package(
    name: "TokenizerBenchmark",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(url: "https://github.com/huggingface/swift-transformers.git", exact: "1.4.0"),
        .package(
            url: "https://github.com/ordo-one/benchmark.git", exact: "1.39.1",
            traits: ["MallocInterposer"]),
    ],
    targets: [
        .systemLibrary(name: "CRustTokenizers"),
        .target(
            name: "RustTokenizers",
            dependencies: ["CRustTokenizers"],
            linkerSettings: [
                .unsafeFlags(["-L", root.appending(path: "Rust/target/release").path])
            ]
        ),
        .executableTarget(
            name: "TokenizerBenchmarks",
            dependencies: [
                "RustTokenizers",
                .product(name: "Tokenizers", package: "swift-transformers"),
                .product(name: "Benchmark", package: "benchmark"),
            ],
            path: "Benchmarks/TokenizerBenchmarks",
            resources: [.copy("Fixtures")],
            plugins: [.plugin(name: "BenchmarkPlugin", package: "benchmark")]
        ),
    ]
)

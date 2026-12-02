# GPT-2 tokenizer benchmark in Swift

**GPT-2 is an easy tokenizer to compare.** Both implementations load the same public byte-level BPE vocabulary and merges. The bundled fixture contains the tokenizer files and the model configuration used to resolve the Swift tokenizer class. [GPT-2 fixture revision](https://huggingface.co/openai-community/gpt2/tree/607a30d783dfa663caf39e06633721c8d4cfcd7e)

The package compares **swift-transformers 1.4.0** with **Hugging Face Tokenizers v1.0.0-rc.5** through the `RustTokenizer` Swift wrapper. It pins ordo-one/benchmark **1.39.1** and includes both dependency lockfiles. [swift-transformers](https://github.com/huggingface/swift-transformers/tree/1.4.0) · [Tokenizers RC](https://github.com/huggingface/tokenizers/releases/tag/v1.0.0-rc.5) · [Benchmark](https://github.com/ordo-one/benchmark/tree/1.39.1)

## Run on macOS

The package targets macOS 26 or later. Use Swift 6.3 or later and a current Rust toolchain for the same architecture as Swift. Run these commands from the package directory.

```sh
cargo build --manifest-path Rust/Cargo.toml --release --locked --target-dir Rust/target
swift package --only-use-versions-from-resolved-file benchmark --target GPT2Benchmarks --no-progress
```

The first build fetches the locked dependencies. SwiftPM copies the GPT-2 JSON files together into the benchmark target’s resource bundle. The Benchmark command plugin builds the executable in release mode. Add `--filter '^encode/'` to run only the encode cases. To collect latency and allocation statistics in separate runs, append the appropriate options to the benchmark command.

- Latency only uses `--metric wallClock`.
- Allocation metrics only use `--metric mallocCountTotal --metric mallocBytesCount`.

## What is measured

Each sample is a single synchronous Swift call using a warmed tokenizer and fixed text or token IDs. The short case is a 48-byte sentence with emoji and consecutive spaces. The long case is 1,077 bytes of English, Polish, Japanese, and emoji. Each library uses its default caching behavior. Each case’s typed `setup:` closure checks the known GPT-2 greeting IDs and verifies that both implementations produce identical IDs and decoded UTF-8 bytes for its input. Benchmark passes the selected tokenizer to the measured closure and supplies the shared token IDs for decode. [Benchmark setup documentation](https://github.com/ordo-one/benchmark/blob/1.39.1/Sources/Benchmark/Documentation.docc/WritingBenchmarks.md#customize-startupteardown-code-for-benchmarks)

Both encode APIs return `[Int]` with special-token insertion disabled. Both decode APIs accept the same `[Int]` and return a Swift `String` with special-token filtering disabled. The Rust path includes the C ABI call, token ID conversion, and the cost of copying Rust-owned results into Swift values. The wrapper canonicalizes the legacy GPT-2 JSON once on load and uses the RC’s `encode_into` and `decode` for inference. Parsing, canonicalization, disk access, and parity checks occur before measurement.

The allocation metrics report allocator calls and gross allocated bytes during each measured operation, including transient Swift and Rust allocations. The default run collects latency and allocations together. [Benchmark metric definitions](https://github.com/ordo-one/benchmark/blob/1.39.1/Sources/Benchmark/BenchmarkMetric.swift)

## Results

All eight cases passed parity on an M1 MacBook Air with macOS 27.3, Apple Swift 6.4.2, and Rust 1.98.1. The tables show p50 per Swift call from separate release runs. The latency run used the same build with allocation counting disabled.

### Latency

| Operation | Input | swift-transformers (µs) | Rust wrapper (µs) | Latency ratio |
|---|---|---:|---:|---:|
| Encode | Short | 33.759 | 0.542 | 62.3× |
| Encode | Long | 694.783 | 2.625 | 264.7× |
| Decode | Short | 4.919 | 0.459 | 10.7× |
| Decode | Long | 84.095 | 2.875 | 29.3× |

### Allocation activity

| Operation | Input | Swift allocations | Rust wrapper allocations | Swift bytes | Rust wrapper bytes |
|---|---|---:|---:|---:|---:|
| Encode | Short | 146 | 4 | 12,519 | 344 |
| Encode | Long | 2,777 | 4 | 208,895 | 6,716 |
| Decode | Short | 15 | 4 | 1,760 | 288 |
| Decode | Long | 24 | 4 | 28,693 | 4,533 |

See [BenchmarkResults.txt](BenchmarkResults.txt) for the full percentile tables and sample counts.

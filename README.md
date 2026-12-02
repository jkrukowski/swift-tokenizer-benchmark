# GPT-2 and BERT tokenizer benchmarks in Swift

The suite covers GPT-2 byte-level BPE and BERT uncased WordPiece. Each model has its own bundled tokenizer JSON files and model configuration. [GPT-2 fixture revision](https://huggingface.co/openai-community/gpt2/tree/607a30d783dfa663caf39e06633721c8d4cfcd7e) · [BERT fixture revision](https://huggingface.co/google-bert/bert-base-uncased/tree/86b5e0934494bd15c9632b12f734a8a67f723594)

The package compares **swift-transformers 1.4.0** with **Hugging Face Tokenizers v1.0.0-rc.5** through the `RustTokenizer` Swift wrapper. It pins ordo-one/benchmark **1.39.1** and includes both dependency lockfiles. [swift-transformers](https://github.com/huggingface/swift-transformers/tree/1.4.0) · [Tokenizers RC](https://github.com/huggingface/tokenizers/releases/tag/v1.0.0-rc.5) · [Benchmark](https://github.com/ordo-one/benchmark/tree/1.39.1)

## Run on macOS

The package targets macOS 26 or later. Use Swift 6.3 or later and a current Rust toolchain for the same architecture as Swift. Run these commands from the package directory.

```sh
cargo build --manifest-path Rust/Cargo.toml --release --locked --target-dir Rust/target
swift package --only-use-versions-from-resolved-file benchmark --target TokenizerBenchmarks --no-progress
```

The first build fetches the locked dependencies. SwiftPM copies each model’s JSON files into its own folder in the benchmark target’s resource bundle. The Benchmark command plugin builds the executable in release mode. Add `--filter '^bert/'` for BERT or `--filter '^gpt2/'` for GPT-2. To collect latency and allocation statistics in separate runs, append the appropriate options to the benchmark command.

- Latency only uses `--metric wallClock`.
- Allocation metrics only use `--metric mallocCountTotal --metric mallocBytesCount`.

## What is measured

Each sample is a single synchronous Swift call using a warmed tokenizer and fixed text or token IDs. GPT-2 uses the original 48-byte and 1,077-byte inputs with multilingual text and emoji. BERT uses 49-byte and 925-byte English inputs. Compare the backends within each model using its shared input. Each library uses its default caching behavior. Each case’s typed `setup:` closure checks the model’s known greeting IDs and verifies that both implementations produce identical IDs and decoded UTF-8 bytes for its input. Benchmark passes the selected tokenizer to the measured closure and supplies the shared token IDs for decode. [Benchmark setup documentation](https://github.com/ordo-one/benchmark/blob/1.39.1/Sources/Benchmark/Documentation.docc/WritingBenchmarks.md#customize-startupteardown-code-for-benchmarks)

Both encode APIs return `[Int]` with special-token insertion disabled. Both decode APIs accept the same `[Int]` and return a Swift `String` with special-token filtering disabled. The Rust path includes the C ABI call, token ID conversion, and the cost of copying Rust-owned results into Swift values. The wrapper canonicalizes the fixture JSON once on load and uses the RC’s `encode_into` and `decode` for inference. Parsing, canonicalization, disk access, and parity checks occur before measurement.

The allocation metrics report allocator calls and gross allocated bytes during each measured operation, including transient Swift and Rust allocations. The default run collects latency and allocations together. [Benchmark metric definitions](https://github.com/ordo-one/benchmark/blob/1.39.1/Sources/Benchmark/BenchmarkMetric.swift)

## Results

All 16 cases passed parity on an M1 MacBook Air with macOS 27.3, Apple Swift 6.4.2, and Rust 1.100.1. The tables show p50 per Swift call from separate release runs. The latency run used the same build with allocation counting disabled.

### Latency

| Model | Operation | Input | swift-transformers (µs) | Rust wrapper (µs) | Latency ratio |
|---|---|---|---:|---:|---:|
| GPT-2 | Encode | Short | 32.335 | 0.5 | 64.7× |
| GPT-2 | Encode | Long | 663.039 | 2.251 | 294.6× |
| GPT-2 | Decode | Short | 4.251 | 0.416 | 10.2× |
| GPT-2 | Decode | Long | 81.279 | 2.833 | 28.7× |
| BERT | Encode | Short | 57.983 | 1.584 | 36.6× |
| BERT | Encode | Long | 715.263 | 23.295 | 30.7× |
| BERT | Decode | Short | 17.807 | 9.375 | 1.9× |
| BERT | Decode | Long | 240.639 | 136.703 | 1.8× |

### Allocation activity

| Model | Operation | Input | Swift allocations | Rust wrapper allocations | Swift bytes | Rust wrapper bytes |
|---|---|---|---:|---:|---:|---:|
| GPT-2 | Encode | Short | 146 | 4 | 12,519 | 344 |
| GPT-2 | Encode | Long | 2,777 | 4 | 208,895 | 6,716 |
| GPT-2 | Decode | Short | 15 | 4 | 1,760 | 288 |
| GPT-2 | Decode | Long | 24 | 4 | 28,693 | 4,533 |
| BERT | Encode | Short | 428 | 5 | 24,895 | 381 |
| BERT | Encode | Long | 3,933 | 4 | 246,527 | 4,115 |
| BERT | Decode | Short | 112 | 179 | 18,719 | 2,164 |
| BERT | Decode | Long | 1,410 | 2,576 | 276,479 | 33,972 |

See [BenchmarkResults.txt](BenchmarkResults.txt) for the full percentile tables and sample counts.

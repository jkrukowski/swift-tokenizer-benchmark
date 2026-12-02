# GPT-2, BERT, and T5 tokenizer benchmarks in Swift

The suite covers GPT-2 byte-level BPE, BERT base uncased WordPiece, and T5-small SentencePiece Unigram. Each model has its own bundled tokenizer JSON files and model configuration. [GPT-2 fixture revision](https://huggingface.co/openai-community/gpt2/tree/607a30d783dfa663caf39e06633721c8d4cfcd7e) · [BERT fixture revision](https://huggingface.co/google-bert/bert-base-uncased/tree/86b5e0934494bd15c9632b12f734a8a67f723594) · [T5-small fixture revision](https://huggingface.co/google-t5/t5-small/tree/df1b051c49625cf57a3d0d8d3863ed4d13564fe4)

The package compares **swift-transformers 1.4.0** with **Hugging Face Tokenizers v1.0.0-rc.5** through the `RustTokenizer` Swift wrapper. It pins ordo-one/benchmark **1.39.1** and includes both dependency lockfiles. [swift-transformers](https://github.com/huggingface/swift-transformers/tree/1.4.0) · [Tokenizers RC](https://github.com/huggingface/tokenizers/releases/tag/v1.0.0-rc.5) · [Benchmark](https://github.com/ordo-one/benchmark/tree/1.39.1)

## Run on macOS

The package targets macOS 26 or later. Use Swift 6.3 or later and a current Rust toolchain for the same architecture as Swift. Run these commands from the package directory.

```sh
cargo build --manifest-path Rust/Cargo.toml --release --locked --target-dir Rust/target
swift package --only-use-versions-from-resolved-file benchmark --target TokenizerBenchmarks --no-progress
```

The first build fetches the locked dependencies. SwiftPM copies each model’s JSON files into its own folder in the benchmark target’s resource bundle. The Benchmark command plugin builds the executable in release mode. Use `--filter '^gpt2/'`, `--filter '^bert/'`, or `--filter '^t5/'` to run a single model. To collect latency and allocation statistics in separate runs, append the appropriate options to the benchmark command.

- Latency only uses `--metric wallClock`.
- Allocation metrics only use `--metric mallocCountTotal --metric mallocBytesCount`.

## What is measured

Each sample is a single synchronous Swift call using a warmed tokenizer and fixed text or token IDs. GPT-2 uses the original 48-byte and 1,077-byte inputs with multilingual text and emoji. BERT and T5 share the same 49-byte and 925-byte English inputs. Compare the backends within each model using its shared input. Each library uses its default caching behavior. Each case’s typed `setup:` closure checks the model’s known greeting IDs and verifies that both implementations produce identical IDs and decoded UTF-8 bytes for its input. Benchmark passes the selected tokenizer to the measured closure and supplies the shared token IDs for decode. [Benchmark setup documentation](https://github.com/ordo-one/benchmark/blob/1.39.1/Sources/Benchmark/Documentation.docc/WritingBenchmarks.md#customize-startupteardown-code-for-benchmarks)

Both encode APIs return `[Int]` with special-token insertion disabled. Both decode APIs accept the same `[Int]` and return a Swift `String` with special-token filtering disabled. The Rust path includes the C ABI call, token ID conversion, and the cost of copying Rust-owned results into Swift values. The wrapper canonicalizes the fixture JSON once on load and uses the RC’s `encode_into` and `decode` for inference. Parsing, canonicalization, disk access, and parity checks occur before measurement.

The allocation metrics report allocator calls and gross allocated bytes during each measured operation, including transient Swift and Rust allocations. The default run collects latency and allocations together. [Benchmark metric definitions](https://github.com/ordo-one/benchmark/blob/1.39.1/Sources/Benchmark/BenchmarkMetric.swift)

## Results

All 24 cases passed parity on an M1 MacBook Air with macOS 27.3, Apple Swift 6.4.2, and Rust 1.100.1. The tables show p50 per Swift call from separate release runs. The latency run used the same build with allocation counting disabled.

### GPT-2

#### Latency

| Operation | Input | swift-transformers (µs) | Rust wrapper (µs) | Latency ratio |
|---|---|---:|---:|---:|
| Encode | Short | 34.303 | 0.541 | 63.4× |
| Encode | Long | 685.055 | 2.333 | 293.6× |
| Decode | Short | 4.835 | 0.416 | 11.6× |
| Decode | Long | 85.759 | 2.917 | 29.4× |

#### Allocation activity

| Operation | Input | Swift allocations | Rust wrapper allocations | Swift bytes | Rust wrapper bytes |
|---|---|---:|---:|---:|---:|
| Encode | Short | 146 | 4 | 12,519 | 344 |
| Encode | Long | 2,777 | 4 | 208,895 | 6,716 |
| Decode | Short | 15 | 4 | 1,760 | 288 |
| Decode | Long | 24 | 4 | 28,693 | 4,533 |

### BERT

#### Latency

| Operation | Input | swift-transformers (µs) | Rust wrapper (µs) | Latency ratio |
|---|---|---:|---:|---:|
| Encode | Short | 61.599 | 1.666 | 37.0× |
| Encode | Long | 737.279 | 23.263 | 31.7× |
| Decode | Short | 18.175 | 9.879 | 1.8× |
| Decode | Long | 251.519 | 143.487 | 1.8× |

#### Allocation activity

| Operation | Input | Swift allocations | Rust wrapper allocations | Swift bytes | Rust wrapper bytes |
|---|---|---:|---:|---:|---:|
| Encode | Short | 428 | 5 | 24,895 | 381 |
| Encode | Long | 3,933 | 4 | 246,527 | 4,113 |
| Decode | Short | 112 | 179 | 18,719 | 2,164 |
| Decode | Long | 1,410 | 2,576 | 276,479 | 33,972 |

### T5

#### Latency

| Operation | Input | swift-transformers (µs) | Rust wrapper (µs) | Latency ratio |
|---|---|---:|---:|---:|
| Encode | Short | 176.127 | 2.041 | 86.3× |
| Encode | Long | 3430.4 | 29.551 | 116.1× |
| Decode | Short | 16.927 | 1.708 | 9.9× |
| Decode | Long | 223.999 | 20.463 | 10.9× |

#### Allocation activity

| Operation | Input | Swift allocations | Rust wrapper allocations | Swift bytes | Rust wrapper bytes |
|---|---|---:|---:|---:|---:|
| Encode | Short | 1,875 | 8 | 84,159 | 2,169 |
| Encode | Long | 36,003 | 27 | 1,571,839 | 48,092 |
| Decode | Short | 76 | 35 | 4,896 | 1,413 |
| Decode | Long | 726 | 423 | 76,192 | 22,749 |

See [BenchmarkResults.txt](BenchmarkResults.txt) for the full percentile tables and sample counts.

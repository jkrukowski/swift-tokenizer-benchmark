# GPT-2 tokenizer benchmark in Swift

**GPT-2 is an easy tokenizer to compare.** Both implementations load the same public byte-level BPE vocabulary and merges. The bundled fixture contains the tokenizer files and the model configuration used to resolve the Swift tokenizer class. [GPT-2 fixture revision](https://huggingface.co/openai-community/gpt2/tree/607a30d783dfa663caf39e06633721c8d4cfcd7e)

The package compares **swift-transformers 1.4.0** with **Hugging Face Tokenizers v1.0.0-rc.5** through the `RustTokenizer` Swift wrapper. It pins ordo-one/benchmark **1.39.1** and includes both dependency lockfiles. [swift-transformers](https://github.com/huggingface/swift-transformers/tree/1.4.0) · [Tokenizers RC](https://github.com/huggingface/tokenizers/releases/tag/v1.0.0-rc.5) · [Benchmark](https://github.com/ordo-one/benchmark/tree/1.39.1)

## Run on macOS

The package targets macOS 26 or later. Use Swift 6.3 or later and a current Rust toolchain for the same architecture as Swift. Run these commands from the package directory.

```sh
cargo build --manifest-path Rust/Cargo.toml --release --locked --target-dir Rust/target
swift package --only-use-versions-from-resolved-file benchmark --target GPT2Benchmarks --no-progress
```

The first build fetches the locked dependencies. The tokenizer fixture ships with the package. The Benchmark command plugin builds the executable in release mode. Add `--filter '^encode/'` to run only the encode cases.

## What is measured

Each sample is a single synchronous Swift call using a warmed tokenizer and fixed text or token IDs. The short case is a 48-byte sentence with emoji and consecutive spaces. The long case is 1,077 bytes of English, Polish, Japanese, and emoji. Each library uses its default caching behavior. Benchmark setup loads both tokenizers, checks a known GPT-2 token ID vector, requires identical token IDs and decoded UTF-8 bytes for each timed input, and prepares the shared decode IDs.

Both encode APIs return `[Int]` with special-token insertion disabled. Both decode APIs accept the same `[Int]` and return a Swift `String` with special-token filtering disabled. The Rust path includes the C ABI call, token ID conversion, and the cost of copying Rust-owned results into Swift values. The wrapper canonicalizes the legacy GPT-2 JSON once on load and uses the RC’s `encode_into` and `decode` for inference. Parsing, canonicalization, disk access, and parity checks occur before measurement.

## Results

Two runs completed on an M1 MacBook Air with macOS 27.3, Apple Swift 6.4.2, and Rust 1.98.1. Both runs passed parity for all cases. The table shows median wall-clock latency per Swift call from the second run.

| Operation | Input | swift-transformers (µs) | Rust wrapper (µs) | Latency ratio |
|---|---|---:|---:|---:|
| Encode | Short | 28.511 | 0.459 | 62.1× |
| Encode | Long | 599.039 | 2.293 | 261.2× |
| Decode | Short | 4.083 | 0.333 | 12.3× |
| Decode | Long | 81.855 | 2.793 | 29.3× |

See [BenchmarkResults.txt](BenchmarkResults.txt) for the full percentile tables and sample counts from both runs.

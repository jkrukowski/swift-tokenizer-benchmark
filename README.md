# Swift vs. Rust Tokenizer Benchmarks

Compares swift-transformers 1.4.0 with a Swift wrapper over Hugging Face Tokenizers v1.0.0-rc.5 using ordo-one/benchmark 1.39.1. The bundled tokenizers are GPT-2 (byte-level BPE), BERT base uncased (WordPiece), and T5-small (Unigram). [swift-transformers](https://github.com/huggingface/swift-transformers) · [Hugging Face Tokenizers](https://github.com/huggingface/tokenizers)

## Run on macOS

Requires macOS 26+, Swift 6.3+, and Rust for the same architecture as Swift.

```sh
cargo build --manifest-path Rust/Cargo.toml --release --locked --target-dir Rust/target
swift package --only-use-versions-from-resolved-file benchmark --target TokenizerBenchmarks --no-progress
```

- Select a model with `--filter '^gpt2/'`, `--filter '^bert/'`, or `--filter '^t5/'`.
- Measure latency with `--metric wallClock` or allocations with `--metric mallocCountTotal --metric mallocBytesCount`.

## Results

Median per call on an M1 MacBook Air with macOS 27.3, Swift 6.4.2, and Rust 1.100.1. All 24 cases matched token IDs and decoded bytes. Release runs measured latency and allocations separately after warmup. Rust measurements include the Swift bridge and data conversion. Allocation tables show gross bytes allocated per call.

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

# lm-memory-book-test

**Does 1-bit LLM memory actually work?**

This repo tests whether rolling LoRA fine-tuning on a BitNet b1.58-2B model
genuinely encodes information into adapter weights — not that the system runs,
but that the memory *works*.

Three tests, escalating difficulty:

| Test | Data | Precision | What passes |
|---|---|---|---|
| `test_lm_memory.py` | Synthetic arbitrary facts | Keyword presence | ≥40% facts recalled |
| `test_book_memory.py` | Paullin — *Navy of the American Revolution* (1906) | Keyword + semantic | ≥35% QA pairs recalled |
| `test_almanac_memory.py` | US Nautical Almanac, 1914 — exact star positions | ±0.1 arcminute | ≥15% exact precision |

The nautical almanac test is the hardest possible version: the model must recall
`SHA 146°04.9'` for Arcturus to 0.1 arcminute precision. That value is not
derivable from general knowledge. It can only come from the weights encoding
the actual 1914 table. This is the proof.

---

## Architecture

```
Any conversation / book / table
        │
        ▼
Rolling buffer (JSONL, sliding window)
        │
        ▼ (every N turns)
LoRA fine-tune on BitNet b1.58-2B-4T-bf16
        │
        ▼
merge adapter → GGUF (bitnet.cpp)
        │
        ▼
Memory query: prompt → 50-150 token compressed prefix
        │
        ▼
Main LLM call (any provider) — history replaced by prefix
```

The key insight: **chat history is fine-tuning data**. The 1-bit model
is not called to retrieve text — it is run, and its weights *are* the memory.

---

## Hardware

Designed for **ROG Ally (AMD Ryzen Z1 Extreme, 16 GB unified RAM)**.

| Stage | Time on ROG Ally CPU | RAM peak |
|---|---|---|
| Synthetic test fine-tune | 8–15 min | ~6 GB |
| Book test fine-tune | 25–60 min | ~6 GB |
| Almanac test fine-tune | 30–75 min | ~6 GB |
| Any memory query | 20–30 sec | ~600 MB |

Enable Performance Mode in Armoury Crate before running.
If ROCm is available (Linux), training drops to ~3–5 min.

---

## Setup

### 1. Clone with BitNet submodule

```bash
git clone --recursive https://github.com/slothitude/lm-memory-book-test.git
cd lm-memory-book-test
```

### 2. Create environment

```bash
conda create -n lm-memory python=3.9
conda activate lm-memory
pip install -r requirements.txt
```

### 3. Download BF16 master weights (training target)

```bash
huggingface-cli download microsoft/bitnet-b1.58-2B-4T-bf16 \
    --local-dir ./models/base
```

> **Important**: Use the `-bf16` variant for training. The packed 1.58-bit
> weights cannot be trained against. The GGUF is for inference only.

### 4. Build bitnet.cpp

```bash
cd bitnet_cpp
pip install -r requirements.txt
python setup_env.py -md ../models/base -q i2_s
cd ..
```

### 5. (Optional) Download base GGUF for baseline probes

```bash
huggingface-cli download microsoft/BitNet-b1.58-2B-4T-gguf \
    --local-dir ./models/gguf_base
# Then run setup_env.py pointing at gguf_base
```

---

## Running the tests

### Quick smoke test (~20 min)

```bash
python test_almanac_memory.py --quick --verbose
```

Tests 10 stars only. If the exact-precision rate is above 0% after fine-tuning,
the architecture is working.

### Full test suite

```bash
# Windows (ROG Ally)
run_all.bat

# Linux / macOS
python test_lm_memory.py --verbose --report
python test_book_memory.py --verbose --report
python test_almanac_memory.py --verbose --report
```

### Individual tests

```bash
# Synthetic facts
python test_lm_memory.py [--quick] [--verbose] [--report]

# Paullin history book
python test_book_memory.py [--quick] [--verbose] [--report] [--no-download]

# 1914 Nautical Almanac — star SHA/Dec to 0.1'
python test_almanac_memory.py [--quick] [--verbose] [--report] [--show-data]
```

---

## What the results mean

### Synthetic test

```
Results: 6/8 facts recalled   avg delta: +0.48
Verdict: STRONG — memory encoding is working
```

### Book test

```
  Metric                   Baseline    After    Delta
  Pass rate                   8.0%    52.0%   +44.0%
  Avg score                   0.08     0.54    +0.46
Verdict: STRONG — lm-memory is encoding real book knowledge
```

### Almanac test (the real proof)

```
  Tier       Count     Rate
  EXACT          9    18.0%   ████
  NEAR          14    28.0%   ████████
  DEGREE         7    14.0%   ████
  MISS          20    40.0%   ████████████

  Exact precision rate:   18.0%
  Within 1 arcmin rate:   46.0%
Verdict: STRONG — lm-memory encoding navigational tables into weights
```

Any EXACT hits on the almanac test mean the adapter is encoding values
to 0.1 arcminute precision. That cannot happen by chance or general knowledge.
It can only happen if the weights contain the table.

---

## Why these books

**Synthetic facts** — arbitrary, generated with a fixed seed. Base model cannot
know `sk-vr9x...` or `error code 137`. Delta is clean.

**Paullin (1906 PhD dissertation)** — only ~275 Gutenberg downloads. Dense
administrative facts: committee compositions, ship tonnages, vote dates.
Almost certainly not in BitNet's training data.

**1914 Nautical Almanac** — year-specific star positions to 0.1'. Even if
a modern almanac was in training data, epoch precession means 1914 values
differ. `SHA Arcturus = 146°04.9'` for 1914.0. Cannot be guessed.

---

## The lm-memory claim

> *Chat history is not RAG source material. It is fine-tuning data.*
> *The weights become the memory.*

This repo tests whether that claim is true. The nautical almanac test
is specifically designed so that partial credit is impossible — either
the model recalls `146°04.9'` or it doesn't.

If the exact-precision rate rises significantly above baseline after
fine-tuning, the claim is proven.

---

## Related

- [lm-memory](https://github.com/slothitude/lm-memory) — the full library
- [BitNet](https://github.com/microsoft/BitNet) — bitnet.cpp inference
- [BitNet-b1.58-2B-4T](https://huggingface.co/microsoft/bitnet-b1.58-2B-4T) — model
- [TurboQuant](https://arxiv.org/abs/2504.19874) — KV cache compression (ICLR 2026)

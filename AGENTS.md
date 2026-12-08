<!--
SPDX-FileCopyrightText: 2026 James Harton

SPDX-License-Identifier: Apache-2.0
-->

# AGENTS.md

Guidance for coding agents working on `bb_estimator_yolo`.

## What this package is

YOLO-family codecs for the `:object_detection` task, in the
`BB.Estimator.Yolo` namespace. There is no estimator here: models name a
codec from this package, and `BB.Estimator.ObjectDetection` runs them.

## Design decisions worth not re-litigating

- **No wrapper estimator.** The estimator names only a model, so a
  `BB.Estimator.Yolo` estimator would add a name and nothing else.
- **Only ship a codec that has run against a real artefact** and produced
  correct boxes. `YoloX` is checked in the test suite against Megvii's
  YOLOX-nano ONNX and YOLOX's own test image; the dog, bicycle and car come
  out at YOLOX's published scores.
- **Dequantise lazily.** A quantised output is read value by value with
  `BB.Inference.Quantisation.value/5`; most rows fail on objectness, so most
  of the tensor is never converted.
- **Image preparation is `BB.Inference.Image`'s,** carried out by the
  model's runtime. A codec here only supplies its defaults.

## Testing notes

- The test build runs the `:bb_inference` compiler, which downloads
  YOLOX-nano (3.6 MB) into the shared cache the first time. The test image
  is fetched through the same cache at test time, so neither is kept in the
  repository. Offline, with an empty cache, the real-artefact test fails with
  the reason.
- Synthetic tests build output tensors by hand for the quantised and
  mismatch cases.

## Running things

```bash
BB_VERSION=local mix check --no-retry
```

## Licensing headers

Every source file carries an SPDX header. A new file credits the user you're
working for, from `git config user.name`, with the current year.

<!--
SPDX-FileCopyrightText: 2026 James Harton

SPDX-License-Identifier: Apache-2.0
-->

# BB.Estimator.Yolo Usage Rules

`bb_estimator_yolo` provides model codecs for YOLO-family detectors. See
`bb_inference`'s rules for models and `bb_estimator_object_detection`'s for
the estimator; this file covers only what is specific here.

## Core principles

1. **A codec goes on the model**, as `codec`. There is no YOLO estimator; use
   `BB.Estimator.ObjectDetection`.
2. **Match the codec's options to the artefact.** The defaults are
   Megvii's. A conversion by someone else may take a different colour order
   or normalisation; check its documentation.

## Wiring it in

```elixir
model :detector do
  runtime BB.Inference.OpenCV
  source "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_nano.onnx"
  sha256 "c789161ed43c8269fcd4e67c67eeeb4e80c622da2eb296a20bc6007bd18a0b7d"
  codec BB.Estimator.Yolo.YoloX
end
```

## Anti-patterns

- **Using `YoloX` on a model exported with its decode step,** or on another
  YOLO generation's layout. It refuses at load, naming the layout it
  expected.
- **Leaving the defaults on a TFLite conversion.** Detections come out
  weak or wrong without an error.

## Further reading

- [Hexdocs](https://hexdocs.pm/bb_estimator_yolo)
- `BB.Estimator.Yolo.YoloX`

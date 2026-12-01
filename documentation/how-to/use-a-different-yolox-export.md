<!--
SPDX-FileCopyrightText: 2026 James Harton

SPDX-License-Identifier: Apache-2.0
-->

# Use a different YOLOX export

`BB.Estimator.Yolo.YoloX` defaults to the conventions of Megvii's own ONNX
exports. A conversion by somebody else, such as PINTO's TFLite models, can
expect different input. This guide shows how to work out what an export
expects and how to set the codec's options to match.

It assumes you already have a detector running with Megvii's
`yolox_nano.onnx`, as in the
[object detection tutorial](https://hexdocs.pm/bb_estimator_object_detection/01-detect-objects-with-a-camera.html).

## What the codec reads automatically

`YoloX` reads most of what it needs from the model when it loads, so you
never configure these:

- the input's size, and whether it is NCHW (`{1, 3, H, W}`) or NHWC
  (`{1, H, W, 3}`);
- the input's element type: `u8`, `s8` or `f32`;
- the input's quantisation, when the runtime reports it;
- the number of classes, from the output's width;
- the output's quantisation.

A model whose tensors don't fit, such as one exported with YOLOX's decode
step included or a different YOLO generation's layout, fails to load with a
`BB.Error.Invalid.Inference.CodecMismatch` that names the layout expected.
`YoloX` can't run such a model.

## What you need to configure

Nothing in the file says what was done to the pixels before training. These options describe that, and a wrong one produces no error, only
weak or wrong detections:

| Option | What it says | Megvii's default |
|---|---|---|
| `:colour` | Channel order the model takes, `:rgb` or `:bgr` | `:bgr` |
| `:mean` | Subtracted from each channel, in pixel units (0 to 255) | `0.0` |
| `:std` | Each channel is divided by this after subtracting `:mean` | `1.0` |
| `:resize` | `:letterbox` to keep the aspect ratio and pad, or `:stretch` to fill | `:letterbox` |
| `:letterbox_align` | Where a letterboxed image sits: `:top_left` or `:centre` | `:top_left` |
| `:pad` | Grey level of the letterbox padding, before normalisation | `114` |

The model sees `(pixel - mean) / std` in each channel. `:mean` and `:std`
take one number for all three channels, or a `{c1, c2, c3}` tuple in the
model's channel order, which is the order after `:colour` is applied.

## Find the export's preprocessing

The authority is the code that the export's author ran inference with, such
as a demo script, a notebook or a README snippet. Find the step that turns a
loaded image into the input array and translate each operation:

| In the preprocessing code | Option |
|---|---|
| Image loaded with `cv2.imread` and passed on as it is | `colour: :bgr` |
| `cv2.cvtColor(img, cv2.COLOR_BGR2RGB)`, `img[:, :, ::-1]`, or an image loaded with PIL | `colour: :rgb` |
| No scaling; values stay 0 to 255 | `mean: 0.0, std: 1.0` |
| `img / 255.0` and nothing else | `std: 255.0` |
| `/ 255.0`, then a per-channel mean and std such as `[0.485, 0.456, 0.406]` and `[0.229, 0.224, 0.225]` | Multiply both by 255: `mean: {123.675, 116.28, 103.53}, std: {58.395, 57.12, 57.375}` |
| Resized into a padded canvas, image at the top left | `resize: :letterbox, letterbox_align: :top_left` |
| Resized into a padded canvas, image centred | `resize: :letterbox, letterbox_align: :centre` |
| `cv2.resize` straight to the input size | `resize: :stretch` |
| Canvas filled with a value, such as `np.full(..., 114)` | `pad:` that value |

The mean and standard deviation above are ImageNet's. YOLOX's own evaluation
code applies exactly this normalisation, in RGB, in its `legacy` mode for
older checkpoints, so a conversion that started from one of those checkpoints
is likely to expect it.

If the export has no preprocessing code, compare its documentation with
YOLOX's. An export that describes its input as "RGB, normalised" rather than
"0 to 255" is not using Megvii's defaults.

## Check the input tensor

With the robot running, ask for the model's description in `iex`:

```elixir
BB.Inference.describe(MyRobot, :detector)
```

The input tensor's `type` narrows things down:

- **`{:f, 32}`** - the model takes real values, so `:mean` and `:std` decide
  what it sees. The preprocessing code is the only reliable guide.
- **`{:u, 8}` or `{:s, 8}` with a `quantisation`** - the codec quantises for
  you. Give `:mean` and `:std` as you would for the float model; the
  quantisation is folded into the same step. An image input quantised per
  axis isn't supported, and the model fails to load.
- **`{:u, 8}` with no `quantisation`** - the model almost certainly takes
  raw pixels, so leave `:mean` and `:std` at their defaults. On OpenCV, which
  never reports quantisation, check the preprocessing code instead.

The input's shape tells you the size the image is resized to. The layout is
handled for you.

## Set the options

Declare the model with the options you found. PINTO's float32 TFLite
conversion of YOLOX-nano takes RGB with ImageNet's normalisation and keeps
the letterbox defaults:

```elixir
inference do
  model :detector do
    runtime BB.Inference.TFLite
    source "https://s3.ap-northeast-2.wasabisys.com/pinto-model-zoo/132_YOLOX/resources_nano.tar.gz"
    archive_member "resouces_new/saved_model_yolox_nano_416x416/model_float32.tflite"
    sha256 "e1b81f1d116e5865bdc5167c71a3cf0b3fc83c6239eb7633438e7a61324b65f5"

    codec {BB.Estimator.Yolo.YoloX,
           colour: :rgb, mean: {123.675, 116.28, 103.53}, std: {58.395, 57.12, 57.375}}

    labels BB.Estimator.ObjectDetection.Labels.coco80()
  end
end
```

This is the declaration that was checked against YOLOX's test image; the
archive's misspelt `resouces_new` directory is PINTO's. YOLOX models are
trained on COCO's 80 classes, indexed contiguously from 0, so `coco80/0` is
the right label list unless the export was retrained on other classes.

The estimator doesn't change: it names only the model.

## Check the detections

Point the camera at a scene with obvious COCO objects, such as a person, a
cup or a chair, and subscribe to the estimator's output:

```elixir
BB.subscribe(MyRobot, [:sensor, :head, :camera, :objects])
flush()
```

Each `BB.Message.Vision.Detections` lists detections with a `label`, a
`score` and a `box` in frame pixels. Compare them with what you would expect
from the original model on the same scene:

| Symptom | Likely cause |
|---|---|
| Nothing detected, or only a few low-scoring detections | `:mean` or `:std` is wrong |
| Objects found, but with lower scores than expected, or colour-dependent classes confused | `:colour` is swapped |
| Boxes consistently shifted or stretched away from the objects | `:resize` or `:letterbox_align` is wrong |
| Model fails to load with a codec mismatch | Not a raw YOLOX export; `YoloX` can't run it |

Change one option at a time. A wrong normalisation can hide a wrong colour
order, because almost nothing is detected until the normalisation is right.

## Related

- [Detect objects with a camera](https://hexdocs.pm/bb_estimator_object_detection/01-detect-objects-with-a-camera.html)
  sets up the estimator this guide configures.
- [Write a detection codec](https://hexdocs.pm/bb_estimator_object_detection/write-a-detection-codec.html)
  covers models that `YoloX` can't run.
- `BB.Estimator.Yolo.YoloX` lists every option with its default.

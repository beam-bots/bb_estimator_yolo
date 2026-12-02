# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Estimator.Yolo.Test.Robot do
  @moduledoc "Megvii's YOLOX-nano ONNX on OpenCV, fetched by the test build."
  use BB, extensions: [BB.Inference]

  alias BB.Estimator.ObjectDetection.Labels

  inference do
    model :detector do
      runtime BB.Inference.OpenCV

      source "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_nano.onnx"

      sha256 "c789161ed43c8269fcd4e67c67eeeb4e80c622da2eb296a20bc6007bd18a0b7d"
      codec BB.Estimator.Yolo.YoloX
      labels Labels.coco80()
    end
  end

  topology do
    link :base
  end
end

# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Estimator.Yolo.Test.Coco do
  @moduledoc "The 80 COCO class labels, in the order YOLOX was trained on them."

  @labels ~w(person bicycle car motorcycle airplane bus train truck boat traffic_light
             fire_hydrant stop_sign parking_meter bench bird cat dog horse sheep cow elephant
             bear zebra giraffe backpack umbrella handbag tie suitcase frisbee skis snowboard
             sports_ball kite baseball_bat baseball_glove skateboard surfboard tennis_racket
             bottle wine_glass cup fork knife spoon bowl banana apple sandwich orange broccoli
             carrot hot_dog pizza donut cake chair couch potted_plant bed dining_table toilet tv
             laptop mouse remote keyboard cell_phone microwave oven toaster sink refrigerator
             book clock vase scissors teddy_bear hair_drier toothbrush)

  def labels, do: @labels
end

defmodule BB.Estimator.Yolo.Test.Robot do
  @moduledoc "Megvii's YOLOX-nano ONNX on OpenCV, fetched by the test build."
  use BB, extensions: [BB.Inference]

  alias BB.Estimator.Yolo.Test.Coco

  inference do
    model :detector do
      runtime BB.Inference.OpenCV

      source "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_nano.onnx"

      sha256 "c789161ed43c8269fcd4e67c67eeeb4e80c622da2eb296a20bc6007bd18a0b7d"
      codec BB.Estimator.Yolo.YoloX
      labels Coco.labels()
    end
  end

  topology do
    link :base
  end
end

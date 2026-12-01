# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

if Code.ensure_loaded?(Igniter) do
  defmodule Mix.Tasks.BbEstimatorYolo.Install do
    @shortdoc "Installs the YOLO codecs for BB.Estimator.ObjectDetection"
    @moduledoc """
    #{@shortdoc}

    Runs `bb_estimator_object_detection.install`, which installs
    `bb_inference`, then prints a model declaration using YOLOX to paste into
    the robot.

    ## Example

    ```bash
    mix igniter.install bb_estimator_yolo
    ```
    """

    use Igniter.Mix.Task

    @impl Igniter.Mix.Task
    def info(_argv, _parent) do
      %Igniter.Mix.Task.Info{
        composes: ["bb_estimator_object_detection.install"],
        schema: [robot: :string],
        aliases: [r: :robot]
      }
    end

    @impl Igniter.Mix.Task
    def igniter(igniter) do
      igniter
      |> Igniter.compose_task("bb_estimator_object_detection.install", igniter.args.argv)
      |> Igniter.add_notice(notice())
    end

    defp notice do
      """
      bb_estimator_yolo: declare a YOLOX model, which needs bb_inference_opencv
      for its runtime:

          inference do
            model :detector do
              runtime BB.Inference.OpenCV
              source "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_nano.onnx"
              sha256 "c789161ed43c8269fcd4e67c67eeeb4e80c622da2eb296a20bc6007bd18a0b7d"
              codec BB.Estimator.Yolo.YoloX
            end
          end
      """
    end
  end
else
  defmodule Mix.Tasks.BbEstimatorYolo.Install do
    @shortdoc "Installs the YOLO codecs for BB.Estimator.ObjectDetection"
    @moduledoc false
    use Mix.Task

    def run(_argv) do
      Mix.shell().error("""
      The bb_estimator_yolo.install task requires igniter.

          mix igniter.install bb_estimator_yolo
      """)

      exit({:shutdown, 1})
    end
  end
end

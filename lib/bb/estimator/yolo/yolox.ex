# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Estimator.Yolo.YoloX do
  @moduledoc """
  A codec for YOLOX exported without its decode step, as Megvii publish it.

      model :detector do
        runtime BB.Inference.OpenCV
        source "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_nano.onnx"
        sha256 "c789161ed43c8269fcd4e67c67eeeb4e80c622da2eb296a20bc6007bd18a0b7d"
        codec BB.Estimator.Yolo.YoloX
      end

  ## The model

  One image input, `{1, 3, H, W}` or `{1, H, W, 3}`, and one output of
  `{1, anchors, 5 + classes}`, where `anchors` is
  `H/8·W/8 + H/16·W/16 + H/32·W/32`: one row per cell of the stride 8, 16
  and 32 grids, each `{x, y, log w, log h, objectness, class scores...}`,
  grid-relative, with objectness and class scores already through a sigmoid.
  The output may be quantised; only the values read are dequantised, and
  most rows are rejected on objectness alone.

  The candidates overlap, so the estimator suppresses them.

  ## Input conventions

  The defaults are Megvii's: BGR pixels from 0 to 255, letterboxed into the
  top-left corner and padded with grey 114. Conversions by others differ.
  PINTO's TFLite conversion of YOLOX-nano, for instance, takes RGB normalised
  with ImageNet's mean and standard deviation:

      codec {BB.Estimator.Yolo.YoloX,
             colour: :rgb,
             mean: {123.675, 116.28, 103.53},
             std: {58.395, 57.12, 57.375}}

  ## Options

  #{Spark.Options.docs(BB.Estimator.ObjectDetection.Image.options_schema(colour: :bgr, resize: :letterbox, pad: 114))}
  """

  @behaviour BB.Inference.ModelCodec
  @behaviour BB.Estimator.ObjectDetection.Codec

  alias BB.Estimator.ObjectDetection.Codec.Input
  alias BB.Estimator.ObjectDetection.Image
  alias BB.Inference.Description
  alias BB.Inference.Description.Tensor
  alias BB.Inference.Quantisation
  alias BB.Message.Vision.Detections.Detection

  @strides [8, 16, 32]

  @impl BB.Inference.ModelCodec
  def task, do: :object_detection

  @impl BB.Inference.ModelCodec
  def options_schema do
    Spark.Options.new!(Image.options_schema(colour: :bgr, resize: :letterbox, pad: 114))
  end

  @impl BB.Inference.ModelCodec
  def fit(%Description{inputs: [input], outputs: [output]}, opts) do
    with {:ok, spec} <- Image.spec(input, opts),
         {:ok, classes} <- output_layout(output, spec) do
      {:ok, %{spec: spec, output: output, classes: classes, grid: grid(spec.width, spec.height)}}
    end
  end

  def fit(_description, _opts), do: {:error, expected()}

  @impl BB.Inference.ModelCodec
  def encode(%Input{frame: frame, score_threshold: threshold}, state) do
    with {:ok, tensor, transform} <- Image.prepare(frame, state.spec) do
      {:ok, %{state.spec.name => tensor}, {transform, threshold}}
    end
  end

  @impl BB.Inference.ModelCodec
  def decode(outputs, {transform, threshold}, state) do
    %{output: output, classes: classes, grid: grid} = state
    tensor = Map.fetch!(outputs, output.name)
    binary = Nx.to_binary(tensor)
    type = Nx.type(tensor)
    row = 5 + classes
    value = &Quantisation.value(binary, &1, type, output.quantisation, output.shape)

    detections =
      grid
      |> Enum.with_index()
      |> Enum.flat_map(fn {cell, anchor} ->
        candidate(cell, anchor * row, classes, threshold, value, transform)
      end)

    {:ok, detections}
  end

  @impl BB.Estimator.ObjectDetection.Codec
  def nms?(_state), do: true

  defp candidate({grid_x, grid_y, stride}, base, classes, threshold, value, transform) do
    objectness = value.(base + 4)

    with true <- objectness >= threshold,
         {class, class_score} = best_class(base, classes, value),
         score = objectness * class_score,
         true <- score >= threshold do
      centre_x = (value.(base) + grid_x) * stride
      centre_y = (value.(base + 1) + grid_y) * stride
      width = :math.exp(value.(base + 2)) * stride
      height = :math.exp(value.(base + 3)) * stride

      box =
        {centre_x - width / 2, centre_y - height / 2, centre_x + width / 2, centre_y + height / 2}

      [
        %Detection{
          class: class,
          score: min(score * 1.0, 1.0),
          box: Image.to_frame(box, transform)
        }
      ]
    else
      false -> []
    end
  end

  defp best_class(base, classes, value) do
    Enum.reduce(0..(classes - 1), {0, -1.0}, fn class, {_best, best_score} = best ->
      score = value.(base + 5 + class)
      if score > best_score, do: {class, score}, else: best
    end)
  end

  defp output_layout(%Tensor{shape: {1, anchors, row}}, spec) when is_integer(row) and row > 5 do
    if anchors == anchors(spec.width, spec.height),
      do: {:ok, row - 5},
      else: {:error, expected()}
  end

  defp output_layout(_output, _spec), do: {:error, expected()}

  defp anchors(width, height),
    do: Enum.sum(for stride <- @strides, do: div(width, stride) * div(height, stride))

  defp grid(width, height) do
    for stride <- @strides,
        grid_y <- 0..(div(height, stride) - 1),
        grid_x <- 0..(div(width, stride) - 1),
        do: {grid_x, grid_y, stride}
  end

  defp expected do
    "one image input of {1, 3, H, W} or {1, H, W, 3}, and one output of " <>
      "{1, H/8·W/8 + H/16·W/16 + H/32·W/32, 5 + classes}"
  end
end

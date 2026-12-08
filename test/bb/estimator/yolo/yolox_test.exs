# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Estimator.Yolo.YoloXTest do
  use ExUnit.Case, async: false

  alias BB.Estimator.ObjectDetection
  alias BB.Estimator.ObjectDetection.Codec.Input
  alias BB.Estimator.Yolo.Test.Robot
  alias BB.Estimator.Yolo.{TestImage, YoloX}
  alias BB.Inference.Description
  alias BB.Inference.Description.Tensor
  alias BB.Inference.Quantisation
  alias BB.Inference.Test.ScriptedRuntime
  alias BB.Message.Camera.Frame

  describe "Megvii's YOLOX-nano, on OpenCV" do
    @describetag :tmp_dir

    test "finds the dog, the bicycle and the car in YOLOX's test image", %{tmp_dir: tmp_dir} do
      start_supervised!(Robot)
      {:ok, loaded} = BB.Inference.loaded_model(Robot, :detector)
      frame = TestImage.frame(tmp_dir)

      {:ok, candidates} =
        BB.Inference.infer(Robot, loaded, %Input{frame: frame, score_threshold: 0.3})

      best =
        candidates
        |> ObjectDetection.suppress(0.3, 0.45)
        |> best_by_class(loaded.labels)

      # YOLOX's published result for this image with yolox_nano: dog 0.85,
      # bicycle 0.81, car 0.80.
      assert best |> Map.keys() |> Enum.sort() == ["bicycle", "car", "dog"]
      assert_in_delta best["dog"].score, 0.85, 0.02
      assert_in_delta best["bicycle"].score, 0.81, 0.02
      assert_in_delta best["car"].score, 0.80, 0.02

      # Boxes as checked by eye against the 768x576 image: the dog low on the
      # left, the car top right, the bicycle across the middle.
      assert_box_near(best["dog"].box, {133, 207, 325, 543})
      assert_box_near(best["car"].box, {467, 79, 694, 171})
      assert_box_near(best["bicycle"].box, {71, 137, 572, 423})
    end
  end

  describe "fit/2" do
    test "fits a model with the anchors its input size implies" do
      assert {:ok, %{classes: 80}} = fit(description({1, 3, 416, 416}, {1, 3549, 85}))
      assert {:ok, %{classes: 2}} = fit(description({1, 64, 64, 3}, {1, 84, 7}))
    end

    test "says what it expected of the wrong number of anchors" do
      assert {:error, message} = fit(description({1, 3, 416, 416}, {1, 3000, 85}))
      assert message =~ "{1, H/8·W/8 + H/16·W/16 + H/32·W/32, 5 + classes}"
    end

    test "says what it expected of a model with several outputs" do
      outputs = [
        %Tensor{name: "boxes", shape: {1, 10, 4}, type: {:f, 32}},
        %Tensor{name: "scores", shape: {1, 10}, type: {:f, 32}}
      ]

      input = %Tensor{name: "images", shape: {1, 3, 64, 64}, type: {:f, 32}}
      assert {:error, _message} = fit(%Description{inputs: [input], outputs: outputs})
    end
  end

  describe "decode/3" do
    test "decodes one confident cell of a quantised output, dequantising what it reads" do
      # A 64x64 NHWC input gives 8x8 + 4x4 + 2x2 = 84 anchors of 2 classes.
      quantisation = %Quantisation{scale: 0.01, zero_point: 0}
      {:ok, state} = fit(description({1, 64, 64, 3}, {1, 84, 7}, {:u, 8}, quantisation))

      # Anchor 9 is stride 8, cell (1, 1). x and y offsets 0.5 put its centre
      # at (12, 12); log sizes 0 make it 8x8; objectness 0.9 and class 1 at
      # 1.0 score it 0.9.
      rows =
        for anchor <- 0..83 do
          if anchor == 9, do: [50, 50, 0, 0, 90, 10, 100], else: [0, 0, 0, 0, 0, 0, 0]
        end

      outputs = %{"output" => Nx.tensor([rows], type: :u8)}

      {:ok, %{"images" => _image}, context} =
        YoloX.encode(%Input{frame: frame(64, 64), score_threshold: 0.3}, state)

      assert {:ok, [detection]} = YoloX.decode(outputs, context, state)
      assert detection.class == 1
      assert_in_delta detection.score, 0.9, 1.0e-6
      assert_box_near(detection.box, {8, 8, 16, 16}, 1.0e-6)
    end

    test "needs suppression" do
      {:ok, state} = fit(description({1, 3, 416, 416}, {1, 3549, 85}))
      assert YoloX.nms?(state)
      assert YoloX.task() == :object_detection
    end
  end

  test "defaults to Megvii's conventions" do
    {:ok, opts} = Spark.Options.validate([], YoloX.options_schema())
    assert opts[:colour] == :bgr
    assert opts[:resize] == :letterbox
    assert opts[:letterbox_align] == :top_left
    assert opts[:pad] == 114
  end

  defp best_by_class(candidates, labels) do
    labels = List.to_tuple(labels)

    candidates
    |> Enum.group_by(&elem(labels, &1.class))
    |> Map.new(fn {label, found} -> {label, Enum.max_by(found, & &1.score)} end)
  end

  defp fit(description) do
    {:ok, opts} = Spark.Options.validate([], YoloX.options_schema())
    YoloX.fit(%{description | runtime: ScriptedRuntime}, opts)
  end

  defp description(input_shape, output_shape, type \\ {:f, 32}, quantisation \\ nil) do
    %Description{
      inputs: [%Tensor{name: "images", shape: input_shape, type: {:f, 32}}],
      outputs: [
        %Tensor{name: "output", shape: output_shape, type: type, quantisation: quantisation}
      ]
    }
  end

  defp frame(width, height) do
    %Frame{
      format: {:raw, :I420},
      width: width,
      height: height,
      data: :binary.copy(<<0>>, width * height) <> :binary.copy(<<128>>, div(width * height, 2))
    }
  end

  defp assert_box_near(actual, expected, delta \\ 10) do
    for {a, e} <- Enum.zip(Tuple.to_list(actual), Tuple.to_list(expected)),
        do: assert_in_delta(a, e, delta)
  end
end

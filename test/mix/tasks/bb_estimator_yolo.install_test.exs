# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule Mix.Tasks.BbEstimatorYolo.InstallTest do
  use ExUnit.Case
  import Igniter.Test

  @moduletag :igniter

  test "installs bb_inference into the robot and shows a YOLOX model" do
    igniter =
      test_project()
      |> Igniter.compose_task("bb.install")
      |> apply_igniter!()
      |> Igniter.compose_task("bb_estimator_yolo.install")

    assert_has_patch(igniter, "lib/test/robot.ex", """
    + |  use BB, extensions: [BB.Inference]
    """)

    assert Enum.any?(igniter.notices, &(&1 =~ "codec BB.Estimator.Yolo.YoloX"))
  end
end

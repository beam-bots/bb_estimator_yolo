# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Estimator.Yolo.TestImage do
  @moduledoc """
  YOLOX's own test image - a dog, a bicycle and a car - fetched and verified
  through `bb_inference`'s download cache rather than kept in this
  repository, and converted to an I420 frame.
  """

  alias BB.Inference.Artefact.Placement
  alias BB.Message.Camera.Frame
  alias Mix.Tasks.Compile.BbInference

  @url "https://raw.githubusercontent.com/Megvii-BaseDetection/YOLOX/main/assets/dog.jpg"
  @sha256 "5a9522051c3cec2bbd2f6323fccba32e8fbf3ddcc2b3e2fd46b04c720bc6f866"

  @doc "The image as a 768x576 `{:raw, :I420}` frame, fetched into `directory` if it isn't cached."
  @spec frame(Path.t()) :: Frame.t()
  def frame(directory) do
    artefact = %{model: :dog, source: @url, archive_member: nil, sha256: @sha256, path: "dog.jpg"}

    {[], _manifest} =
      Placement.place_all([{__MODULE__, artefact}],
        priv_dir: directory,
        cache_dir: BbInference.cache_dir(),
        manifest: %{}
      )

    image = Evision.imread(Path.join(directory, "dog.jpg"))
    {height, width, 3} = image.shape

    data =
      image
      |> Evision.cvtColor(Evision.Constant.cv_COLOR_BGR2YUV_I420())
      |> Evision.Mat.to_binary()

    %Frame{format: {:raw, :I420}, width: width, height: height, data: data}
  end
end

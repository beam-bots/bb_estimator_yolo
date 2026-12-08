# SPDX-FileCopyrightText: 2026 James Harton
#
# SPDX-License-Identifier: Apache-2.0

defmodule BB.Estimator.Yolo.MixProject do
  use Mix.Project

  @moduledoc """
  BB.Inference model codecs for YOLO-family object detectors, for use with bb_estimator_object_detection.
  """

  @version "0.1.1"

  def project do
    [
      aliases: aliases(),
      app: :bb_estimator_yolo,
      compilers: compilers(Mix.env()),
      consolidate_protocols: Mix.env() == :prod,
      deps: deps(),
      description: @moduledoc,
      dialyzer: dialyzer(),
      docs: docs(),
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      package: package(),
      start_permanent: Mix.env() == :prod,
      version: @version
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp dialyzer do
    [
      plt_add_apps: [:mix]
    ]
  end

  defp package do
    [
      files: ~w(lib .formatter.exs mix.exs README* CHANGELOG* LICENSE* usage-rules.md),
      maintainers: ["James Harton <james@harton.nz>"],
      licenses: ["Apache-2.0"],
      links: %{
        "Source" => "https://github.com/beam-bots/bb_estimator_yolo",
        "Sponsor" => "https://github.com/sponsors/jimsynz"
      }
    ]
  end

  defp docs do
    [
      main: "readme",
      logo: "assets/logo.png",
      extras:
        ["README.md", "CHANGELOG.md"]
        |> Enum.concat(Path.wildcard("documentation/**/*.{md,livemd,cheatmd}")),
      groups_for_extras: [
        "How-to Guides": ~r/how-to\//
      ],
      source_ref: "main",
      source_url: "https://github.com/beam-bots/bb_estimator_yolo"
    ]
  end

  defp aliases, do: []

  defp bb_dep(default, package \\ :bb) do
    case System.get_env("BB_VERSION") do
      nil -> default
      "local" -> [path: "../#{package}", override: true]
      "main" -> [git: "https://github.com/beam-bots/#{package}.git", override: true]
      version -> "~> #{version}"
    end
  end

  defp deps do
    [
      {:bb, bb_dep("~> 0.34")},
      {:bb_estimator_object_detection, bb_dep("~> 0.3", :bb_estimator_object_detection)},
      {:bb_inference, bb_dep("~> 0.2.1", :bb_inference)},
      {:nx, "~> 1.0"},

      # The codecs are tested against the real artefacts they were written for.
      test_only(:bb_inference_opencv, bb_dep("~> 0.1.1", :bb_inference_opencv)),

      # dev/test
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_check, "~> 0.16", only: [:dev, :test], runtime: false},
      {:ex_doc, ">= 0.0.0", only: [:dev, :test], runtime: false},
      {:git_ops, "~> 2.9", only: [:dev, :test], runtime: false},
      {:igniter, "~> 0.6", only: [:dev, :test], runtime: false},
      {:usage_rules, "~> 1.2", only: [:dev], runtime: false}
    ]
  end

  defp test_only(app, requirement) when is_binary(requirement),
    do: {app, requirement, only: :test}

  defp test_only(app, opts), do: {app, Keyword.put(opts, :only, :test)}

  # The test robots' artefacts are placed by bb_inference's compiler, as they
  # would be in an application.
  defp compilers(:test), do: Mix.compilers() ++ [:bb_inference]
  defp compilers(_), do: Mix.compilers()

  defp elixirc_paths(env) when env in [:dev, :test], do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]
end

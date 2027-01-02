defmodule ExPlain.MixProject do
  use Mix.Project

  @repo_url "https://github.com/sgerrand/ex_plain"
  @version "0.3.5"

  def project do
    [
      app: :ex_plain,
      version: @version,
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: ExCoveralls],

      # Hex
      package: package(),
      description: description(),
      source_url: @repo_url,

      # Docs
      name: "ExPlain",
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:crypto, :logger]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.html": :test,
        "coveralls.lcov": :test
      ]
    ]
  end

  defp deps do
    [
      {:req, "~> 0.6 and >= 0.6.1"},
      {:jason, "~> 1.0"},
      {:excoveralls, "~> 0.18", only: :test},
      {:plug, "~> 1.0", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:ex_doc, ">= 0.0.0", only: :dev, runtime: false}
    ]
  end

  defp description do
    "Elixir client for the Plain GraphQL API"
  end

  defp docs do
    [
      extras: ["README.md", "CHANGELOG.md", "LICENSE"],
      main: "readme",
      source_ref: "v#{@version}",
      source_url: @repo_url
    ]
  end

  defp package do
    [
      licenses: ["BSD-2-Clause"],
      links: %{
        "GitHub" => @repo_url,
        "Changelog" => "https://hexdocs.pm/ex_plain/changelog.html"
      }
    ]
  end
end

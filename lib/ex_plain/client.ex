defmodule ExPlain.Client do
  @moduledoc """
  Holds the configured HTTP client used to communicate with the Plain API.

  Create one with `ExPlain.new/1` and pass it as the first argument to every
  domain function.
  """

  alias ExPlain.Error

  @enforce_keys [:req]
  defstruct [:req]

  @type t :: %__MODULE__{req: Req.Request.t()}

  @spec new(String.t(), String.t(), keyword()) :: t()
  def new(api_key, base_url, extra_req_opts \\ []) do
    req =
      [
        url: base_url,
        receive_timeout: 30_000,
        headers: %{
          "content-type" => "application/json",
          "authorization" => "Bearer #{api_key}"
        }
      ]
      |> Keyword.merge(extra_req_opts)
      |> Req.new()

    %__MODULE__{req: req}
  end

  @spec execute(t(), String.t(), map()) :: {:ok, map()} | {:error, Error.t()}
  def execute(%__MODULE__{req: req}, document, variables \\ %{}) do
    body = %{query: document, variables: variables}

    case Req.post(req, json: body) do
      {:ok, response} -> handle_response(response)
      {:error, exception} -> {:error, Error.new(:unknown, Exception.message(exception))}
    end
  end

  defp handle_response(%{status: status}) when status in [401, 403] do
    {:error, Error.new(:forbidden, "Authentication failed. Please check the provided API key.")}
  end

  defp handle_response(%{status: 400, body: body}) do
    message = error_message(body) || "Malformed query, missing or invalid arguments."
    {:error, Error.new(:bad_request, message)}
  end

  defp handle_response(%{status: status}) when status in 500..599 do
    {:error, Error.new(:internal_server_error, "Internal server error.")}
  end

  defp handle_response(%{status: 200, body: %{"errors" => [%{"message" => message} | _]}}) do
    {:error, Error.new(:graphql_error, message)}
  end

  defp handle_response(%{status: 200, body: %{"data" => data}}), do: {:ok, data}

  defp handle_response(%{status: status, body: body}) do
    message = error_message(body) || "Unexpected response from Plain."
    {:error, Error.new(:unknown, "HTTP #{status}: #{message}")}
  end

  # Proxies and gateways can answer with a body that is not JSON.
  defp error_message(%{"errors" => [%{"message" => message} | _]}), do: message
  defp error_message(_body), do: nil
end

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

  # Added to each wait so that waiting processes do not all retry at once.
  @max_jitter_ms 1_000

  @spec new(String.t(), String.t(), keyword()) :: t()
  def new(api_key, base_url, extra_opts \\ []) do
    {retry_opts, req_opts} = pop_retry_opts(extra_opts)

    req =
      [
        url: base_url,
        receive_timeout: 30_000,
        headers: %{
          "content-type" => "application/json",
          "authorization" => "Bearer #{api_key}"
        }
      ]
      |> Keyword.merge(req_opts)
      |> Keyword.merge(retry_opts)
      |> Req.new()

    %__MODULE__{req: req}
  end

  # Req's own retry options still work when `:rate_limit_retries` is not given.
  defp pop_retry_opts(opts) do
    case Keyword.pop(opts, :rate_limit_retries, :not_given) do
      {:not_given, req_opts} ->
        {[], req_opts}

      {retries, req_opts} ->
        reject_req_retry_opts!(req_opts)
        {retry_opts(retries), req_opts}
    end
  end

  defp reject_req_retry_opts!(req_opts) do
    for option <- [:retry, :retry_delay, :max_retries], Keyword.has_key?(req_opts, option) do
      raise ArgumentError, ":rate_limit_retries cannot be used together with #{inspect(option)}"
    end
  end

  defp retry_opts(0), do: []

  defp retry_opts(retries) when is_integer(retries) and retries > 0 do
    [retry: &retry_rate_limited/2, max_retries: retries]
  end

  defp retry_opts(retries) do
    raise ArgumentError,
          "expected :rate_limit_retries to be a non-negative integer, got: #{inspect(retries)}"
  end

  # Without a `retry-after` header, Plain asks for a smaller request, so sending
  # the same one again would not help.
  defp retry_rate_limited(_request, %Req.Response{status: 429} = response) do
    case retry_after(response) do
      nil -> false
      seconds -> {:delay, seconds * 1_000 + :rand.uniform(@max_jitter_ms)}
    end
  end

  defp retry_rate_limited(_request, _response_or_exception), do: false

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

  defp handle_response(%{status: 429, body: body} = response) do
    message = error_message(body) || "Rate limit exceeded."
    {:error, %{Error.new(:rate_limited, message) | retry_after: retry_after(response)}}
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

  defp retry_after(response) do
    with [value | _] <- Req.Response.get_header(response, "retry-after"),
         {seconds, ""} when seconds >= 0 <- Integer.parse(value) do
      seconds
    else
      _ -> nil
    end
  end

  # Proxies and gateways can answer with a body that is not JSON.
  defp error_message(%{"errors" => [%{"message" => message} | _]}), do: message
  defp error_message(_body), do: nil
end

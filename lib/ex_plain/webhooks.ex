defmodule ExPlain.Webhooks do
  @moduledoc """
  Operations for managing webhook targets in Plain, and for checking the webhook
  requests that Plain sends you.

  ## Receiving webhooks

  Anyone can send a request to your webhook URL. Use `verify/4` to check that it
  came from Plain.

  It needs the request body exactly as Plain sent it. Phoenix parses the body before
  your controller runs, so keep a copy of the original:

      defmodule MyAppWeb.RawBody do
        def read_body(conn, opts) do
          with {:ok, body, conn} <- Plug.Conn.read_body(conn, opts) do
            {:ok, body, Plug.Conn.assign(conn, :raw_body, body)}
          end
        end
      end

  Tell `Plug.Parsers` to use it, in your endpoint:

      plug Plug.Parsers,
        parsers: [:urlencoded, :multipart, :json],
        pass: ["*/*"],
        body_reader: {MyAppWeb.RawBody, :read_body, []},
        json_decoder: Phoenix.json_library()

  Then check each request in your controller:

      def create(conn, _params) do
        signature = conn |> get_req_header("plain-request-signature") |> List.first()
        secret = System.fetch_env!("PLAIN_WEBHOOK_SECRET")

        case ExPlain.Webhooks.verify(conn.assigns.raw_body, signature, secret) do
          {:ok, event} ->
            handle_event(event["type"], event["payload"])
            send_resp(conn, 200, "")

          {:error, _error} ->
            send_resp(conn, 403, "")
        end
      end
  """

  alias ExPlain.{Client, Error, Operations, PageInfo}
  alias ExPlain.Webhooks.WebhookTarget

  import ExPlain.Util,
    only: [
      build_pagination_vars: 1,
      wrap_input: 1,
      fetch_one: 5,
      list_connection: 5,
      run_mutation: 5
    ]

  @default_tolerance 300

  @doc "Returns a paginated list of webhook targets."
  @spec list(Client.t(), keyword()) ::
          {:ok, %{nodes: [WebhookTarget.t()], page_info: PageInfo.t()}} | {:error, Error.t()}
  def list(client, opts \\ []) do
    variables = build_pagination_vars(opts)

    list_connection(
      client,
      Operations.webhook_targets(),
      variables,
      "webhookTargets",
      &WebhookTarget.from_map/1
    )
  end

  @doc """
  Fetches a webhook target by its Plain ID.
  Returns `{:ok, nil}` if not found.
  """
  @spec get_by_id(Client.t(), String.t()) ::
          {:ok, WebhookTarget.t() | nil} | {:error, Error.t()}
  def get_by_id(client, webhook_target_id) do
    fetch_one(
      client,
      Operations.webhook_target_by_id(),
      %{webhookTargetId: webhook_target_id},
      "webhookTarget",
      &WebhookTarget.from_map/1
    )
  end

  @doc """
  Creates a new webhook target.

  The `input` map must include `:url`, `:description`, `:is_enabled` and
  `:event_subscriptions` (list of `%{event_type: "..."}` maps). Optional: `:version`.

  ## Example

      ExPlain.Webhooks.create(client, %{
        url: "https://example.com/webhooks/plain",
        description: "New threads",
        is_enabled: true,
        event_subscriptions: [%{event_type: "thread.thread_created"}]
      })
  """
  @spec create(Client.t(), map()) :: {:ok, WebhookTarget.t()} | {:error, Error.t()}
  def create(client, input) do
    run_mutation(
      client,
      Operations.create_webhook_target(),
      wrap_input(input),
      "createWebhookTarget",
      &WebhookTarget.from_map(&1["webhookTarget"])
    )
  end

  @doc """
  Updates a webhook target.

  The `input` map must include `:webhook_target_id`. Wrap `:url`, `:description`,
  `:is_enabled` and `:version` in a `:value` map. Pass `:event_subscriptions` as a
  plain list.

  ## Example

      ExPlain.Webhooks.update(client, %{
        webhook_target_id: "whTarget_01HX...",
        is_enabled: %{value: false}
      })
  """
  @spec update(Client.t(), map()) :: {:ok, WebhookTarget.t()} | {:error, Error.t()}
  def update(client, input) do
    run_mutation(
      client,
      Operations.update_webhook_target(),
      wrap_input(input),
      "updateWebhookTarget",
      &WebhookTarget.from_map(&1["webhookTarget"])
    )
  end

  @doc "Deletes a webhook target."
  @spec delete(Client.t(), String.t()) :: {:ok, :deleted} | {:error, Error.t()}
  def delete(client, webhook_target_id) do
    variables = %{input: %{webhookTargetId: webhook_target_id}}

    run_mutation(
      client,
      Operations.delete_webhook_target(),
      variables,
      "deleteWebhookTarget",
      fn _ -> :deleted end
    )
  end

  @doc """
  Checks that a webhook request came from Plain and was sent recently.

  Returns `{:ok, event}` with the decoded request body, or an error of type
  `:invalid_webhook`. The event is a plain map with the same string keys that Plain
  sends, such as `"type"` and `"payload"`.

  ## Arguments

    * `raw_body` - the request body exactly as received. Decoding and encoding it
      again can change it, and then the signature no longer matches.
    * `signature` - the value of the `Plain-Request-Signature` header. `nil` counts
      as an invalid signature.
    * `secret` - your workspace's secret, found in Plain under
      **Settings** → **Request signing**. Raises `ArgumentError` if it is empty.

  ## Options

    * `:tolerance` - how many seconds the time of sending may differ from the
      current time. Defaults to `#{@default_tolerance}`. This stops someone from
      sending a copy of an old request much later.

  Within that time the same event can still arrive more than once. Use `event["id"]`
  to skip events that you have already handled.

  ## Example

      {:ok, event} = ExPlain.Webhooks.verify(raw_body, signature, secret)
      event["type"]
      #=> "thread.thread_created"
  """
  @spec verify(binary(), String.t() | nil, String.t(), keyword()) ::
          {:ok, map()} | {:error, Error.t()}
  def verify(raw_body, signature, secret, opts \\ [])

  def verify(raw_body, signature, secret, opts)
      when is_binary(raw_body) and is_binary(secret) and secret != "" do
    tolerance = Keyword.get(opts, :tolerance, @default_tolerance)

    with :ok <- check_signature(raw_body, signature, secret),
         {:ok, event} <- decode_event(raw_body),
         :ok <- check_sent_at(event, tolerance) do
      {:ok, event}
    else
      {:error, message} -> {:error, Error.new(:invalid_webhook, message)}
    end
  end

  def verify(raw_body, _signature, _secret, _opts) when is_binary(raw_body) do
    raise ArgumentError, "expected the webhook secret to be a non-empty string"
  end

  defp check_signature(raw_body, signature, secret) when is_binary(signature) do
    expected = :hmac |> :crypto.mac(:sha256, secret, raw_body) |> Base.encode16(case: :lower)

    # `hash_equals/2` takes the same time wherever the values differ, so the time
    # gives nothing away. It raises when the sizes differ.
    if byte_size(signature) == byte_size(expected) and :crypto.hash_equals(signature, expected) do
      :ok
    else
      {:error, "The signature does not match."}
    end
  end

  defp check_signature(_raw_body, _signature, _secret), do: {:error, "The signature is missing."}

  defp decode_event(raw_body) do
    case Jason.decode(raw_body) do
      {:ok, event} when is_map(event) -> {:ok, event}
      _ -> {:error, "The body is not a JSON object."}
    end
  end

  # The time is part of the signed body, so it cannot be changed without the secret.
  defp check_sent_at(event, tolerance) do
    with %{"webhookMetadata" => %{"webhookDeliveryAttemptTimestamp" => value}}
         when is_binary(value) <- event,
         {:ok, sent_at, _offset} <- DateTime.from_iso8601(value) do
      if abs(DateTime.diff(DateTime.utc_now(), sent_at, :millisecond)) <= tolerance * 1_000,
        do: :ok,
        else: {:error, "The request was not sent within the last #{tolerance} seconds."}
    else
      _ -> {:error, "The time of sending is missing or invalid."}
    end
  end
end

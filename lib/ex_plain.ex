defmodule ExPlain do
  @moduledoc """
  Elixir client for the [Plain GraphQL API](https://www.plain.com/docs/graphql/introduction).

  ## Getting started

      client = ExPlain.new(api_key: System.fetch_env!("PLAIN_API_KEY"))

      {:ok, customer} = ExPlain.Customers.get_by_email(client, "alice@example.com")
      {:ok, thread} = ExPlain.Threads.create(client, %{
        customer_identifier: %{customer_id: customer.id},
        title: "Cannot log in"
      })

  If your workspace is hosted in the US, pass `region: :us`. The default is `:uk`.

      client = ExPlain.new(api_key: "...", region: :us)

  ## Pagination

  List operations follow the Relay cursor pagination convention. Pass `first:` and
  `after:` (or `last:` and `before:`) keyword options; the response is a map with
  `:nodes` and `:page_info`.

      {:ok, page} = ExPlain.Customers.list(client, first: 50)
      next_cursor = page.page_info.end_cursor
      {:ok, page2} = ExPlain.Customers.list(client, first: 50, after: next_cursor)

  ## Error handling

  All functions return `{:ok, result}` or `{:error, %ExPlain.Error{}}`. Mutation
  errors from the Plain API (validation failures, permission errors) are returned
  as `{:error, %ExPlain.Error{type: :mutation_error, ...}}` with field-level detail
  when available.

  ## Rate limits

  Plain limits how much each workspace can ask for per minute. Over the limit,
  functions return `{:error, %ExPlain.Error{type: :rate_limited}}`, with the number
  of seconds to wait in `:retry_after`.

  To wait and try again automatically, set `:rate_limit_retries`:

      client = ExPlain.new(api_key: "...", rate_limit_retries: 3)

  The calling process sleeps while it waits. If Plain does not say how long to
  wait, the error is returned straight away: split the request into smaller ones.

  ## Testing

  Pass a `plug:` option when creating a client to use `Req.Test` for HTTP stubbing
  without making real network calls:

      # In test_helper.exs:
      Req.Test.allow(MyApp.PlainTest, self())

      # In your test:
      client = ExPlain.new(api_key: "test_key", plug: {Req.Test, MyApp.PlainTest})
      Req.Test.stub(MyApp.PlainTest, fn conn ->
        Req.Test.json(conn, %{"data" => %{"customer" => nil}})
      end)

  """

  alias ExPlain.Client

  @base_urls %{
    uk: "https://core-api.uk.plain.com/graphql/v1",
    us: "https://core-api.us.plain.com/graphql/v1"
  }

  @doc """
  Creates a new `%ExPlain.Client{}`.

  ## Options

    * `:api_key` - required. Your Plain API key (e.g. `"plainApiKey_..."`).
    * `:region` - optional. Where your Plain workspace is hosted: `:uk` or `:us`.
      Defaults to `:uk`.
    * `:base_url` - optional. A custom API endpoint, used instead of the one for
      the region. Cannot be used together with `:region`.
    * `:rate_limit_retries` - optional. How many times to retry a request that Plain
      rate limits. Defaults to `0`. Cannot be used together with Req's `:retry`,
      `:retry_delay` or `:max_retries` options.

  Any additional options are forwarded to `Req.new/1` (e.g. `plug:` for testing).
  The default `receive_timeout` is 30 000 ms and can be overridden here.
  """
  @spec new(keyword()) :: Client.t()
  def new(opts) do
    api_key = Keyword.fetch!(opts, :api_key)
    {url_opts, req_opts} = opts |> Keyword.delete(:api_key) |> Keyword.split([:base_url, :region])
    Client.new(api_key, base_url(Map.new(url_opts)), req_opts)
  end

  defp base_url(%{base_url: _, region: _}) do
    raise ArgumentError, ":region cannot be used together with :base_url"
  end

  defp base_url(%{base_url: base_url}), do: base_url
  defp base_url(%{region: region}) when is_map_key(@base_urls, region), do: @base_urls[region]

  defp base_url(%{region: region}) do
    raise ArgumentError, "expected :region to be :uk or :us, got: #{inspect(region)}"
  end

  defp base_url(%{}), do: @base_urls.uk
end

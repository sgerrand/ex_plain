# ExPlain

[![Test Status](https://github.com/sgerrand/ex_plain/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/sgerrand/ex_plain/actions/workflows/ci.yml)
[![Coverage Status](https://coveralls.io/repos/github/sgerrand/ex_plain/badge.svg?branch=main)](https://coveralls.io/github/sgerrand/ex_plain?branch=main)
[![Hex Version](https://img.shields.io/hexpm/v/ex_plain.svg)](https://hex.pm/packages/ex_plain)
[![Hex Docs](https://img.shields.io/badge/docs-hexpm-blue.svg)](https://hexdocs.pm/ex_plain/)

An Elixir client for the [Plain GraphQL API](https://www.plain.com/docs/graphql/introduction).

## Installation

Add `ex_plain` to your dependencies in `mix.exs`:

<!-- x-release-please-start-version -->

```elixir
def deps do
  [
    {:ex_plain, "~> 0.3.5"}
  ]
end
```

<!-- x-release-please-end -->

## Quick start

```elixir
client = ExPlain.new(api_key: System.fetch_env!("PLAIN_API_KEY"))

# Look up a customer
{:ok, customer} = ExPlain.Customers.get_by_email(client, "alice@example.com")

# Create a thread
{:ok, thread} = ExPlain.Threads.create(client, %{
  customer_identifier: %{customer_id: customer.id},
  title: "Cannot log in"
})
```

If your workspace is hosted in the US, pass `region: :us`. The default is `:uk`.

```elixir
client = ExPlain.new(api_key: "...", region: :us)
```

## Domains covered

| Module | Operations |
| ------ | ---------- |
| `ExPlain.Customers` | upsert, get, list, delete, manage groups |
| `ExPlain.Threads` | create, get, list, assign, label, reply, change status |
| `ExPlain.Companies` | upsert, search, list, set tier |
| `ExPlain.Tenants` | upsert, get, search, list, manage customers, set tier |
| `ExPlain.Tiers` | get, list, add/remove members |
| `ExPlain.Labels` | create, get, list and archive label types |
| `ExPlain.CustomerGroups` | get, list |
| `ExPlain.Events` | create customer and thread timeline events |
| `ExPlain.Users` | get by ID or email |
| `ExPlain.Webhooks` | get, list, create, update, delete webhook targets; verify webhook requests |

## Pagination

List operations follow the Relay cursor pagination convention. Pass `first:` and
`after:` (or `last:` and `before:`) keyword options; the response is a map with
`:nodes` and `:page_info`.

```elixir
{:ok, page} = ExPlain.Customers.list(client, first: 50)
next_cursor = page.page_info.end_cursor
{:ok, page2} = ExPlain.Customers.list(client, first: 50, after: next_cursor)
```

## Error handling

All functions return `{:ok, result}` or `{:error, %ExPlain.Error{}}`. Mutation
errors from Plain (validation failures, permission errors) come back as
`{:error, %ExPlain.Error{type: :mutation_error}}` with field-level detail when
available.

```elixir
case ExPlain.Customers.upsert(client, input) do
  {:ok, %{result: :created, customer: customer}} -> customer
  {:error, %ExPlain.Error{type: :mutation_error, message: msg}} -> {:error, msg}
  {:error, %ExPlain.Error{type: :forbidden}} -> {:error, :unauthorized}
end
```

## Rate limits

When your workspace goes over Plain's rate limit, functions return a
`:rate_limited` error. `retry_after` is the number of seconds to wait, or `nil` if
Plain did not give a time. In that case, split the request into smaller ones.

```elixir
{:error, %ExPlain.Error{type: :rate_limited, retry_after: seconds}} =
  ExPlain.Customers.list(client)
```

Retries are off by default. To wait and try again automatically, set how many
times to retry. The calling process sleeps while it waits.

```elixir
client = ExPlain.new(api_key: "...", rate_limit_retries: 3)
```

## Receiving webhooks

Anyone can send a request to your webhook URL. Check that it came from Plain, and
that it is recent, before you use it:

```elixir
case ExPlain.Webhooks.verify(raw_body, signature, secret) do
  {:ok, event} -> handle_event(event["type"], event["payload"])
  {:error, %ExPlain.Error{type: :invalid_webhook}} -> :reject
end
```

`signature` is the value of the `Plain-Request-Signature` header. `raw_body` must be
the body exactly as Plain sent it. See `ExPlain.Webhooks` for how to get it in Phoenix.

## Testing

Pass a `plug:` option to use `Req.Test` for HTTP stubbing without real network calls:

```elixir
client = ExPlain.new(api_key: "test_key", plug: {Req.Test, __MODULE__})

Req.Test.stub(__MODULE__, fn conn ->
  Req.Test.json(conn, %{"data" => %{"customer" => %{"id" => "c_01", ...}}})
end)
```

## Documentation

Full API documentation is available on [HexDocs](https://hexdocs.pm/ex_plain).

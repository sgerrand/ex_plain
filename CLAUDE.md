# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## About

`ex_plain` is an Elixir client library for the [Plain GraphQL API](https://www.plain.com/docs/graphql/introduction).

Dependencies: `{:req, "~> 0.6 and >= 0.6.1"}` (pulls in `finch` transitively) and `{:jason, "~> 1.0"}` (decodes webhook bodies; `req` needs it too). Test-only: `{:plug, "~> 1.0"}` (needed for `Req.Test`).

## Commands

```bash
mix deps.get           # Install dependencies
mix test               # Run all tests
mix test test/ex_plain/customers_test.exs        # Single test file
mix test test/ex_plain/customers_test.exs:11     # Single test by line
mix format             # Auto-format
mix format --check-formatted   # Format check (used in CI)
mix docs               # Generate ExDoc
```

Check every operation and its inputs against Plain's published schema (needs Node.js):

```bash
npm ci --ignore-scripts --prefix scripts/schema
MIX_ENV=test mix run scripts/schema/capture.exs tmp/requests.json
node scripts/schema/validate.mjs tmp/requests.json
```

When you add an operation, add a call to `scripts/schema/capture.exs`. The check fails without one.

Elixir 1.20.1-otp-29 / Erlang 29.0.2 (via `.tool-versions`).

## Architecture

### Entry point

`ExPlain.new(api_key: "...")` returns `%ExPlain.Client{}`. The client is passed as the first argument to every domain function — this supports multiple simultaneous clients (multi-tenant, test vs. prod).

### Request execution

`ExPlain.Client.execute/3` makes a POST to `https://core-api.uk.plain.com/graphql/v1` (or the US endpoint with `region: :us`) and returns `{:ok, data_map} | {:error, %ExPlain.Error{}}`. All HTTP and GraphQL-level errors are normalized here.

### GraphQL operations

`ExPlain.Operations` holds all query/mutation document strings as `@doc false` functions. Field selections are composed from shared module attributes (e.g. `@customer_fields`, `@thread_fields`) using compile-time string interpolation — no runtime fragment assembly.

### Domain modules

Ten domain modules, each following the same pattern:

| Module | Struct |
| ------ | ------ |
| `ExPlain.Customers` | `ExPlain.Customers.Customer` |
| `ExPlain.Threads` | `ExPlain.Threads.Thread` |
| `ExPlain.Companies` | `ExPlain.Companies.Company` |
| `ExPlain.Tenants` | `ExPlain.Tenants.Tenant` |
| `ExPlain.Tiers` | `ExPlain.Tiers.Tier` |
| `ExPlain.Labels` | `ExPlain.Labels.LabelType`, `ExPlain.Labels.Label` |
| `ExPlain.Events` | `ExPlain.Events.CustomerEvent`, `ExPlain.Events.ThreadEvent` |
| `ExPlain.Users` | `ExPlain.Users.User` |
| `ExPlain.CustomerGroups` | `ExPlain.CustomerGroups.CustomerGroup` |
| `ExPlain.Webhooks` | `ExPlain.Webhooks.WebhookTarget` |

All return `{:ok, result} | {:error, %ExPlain.Error{}}`.

### Shared utilities

- `ExPlain.Util` — `camelize_keys/1` (snake_case → camelCase for GraphQL variables), `build_pagination_vars/1`, `check_mutation_error/1`, `put_if_set/3`, `wrap_input/1`, plus the shared request helpers `fetch_one/5` (single-entity get), `list_connection/6` (paginated list/search), and `run_mutation/5` (mutation + error check). Domain functions should call these rather than hand-rolling the `Client.execute` boilerplate.
- `ExPlain.Actor` — decodes GraphQL union `Actor` (UserActor | CustomerActor | SystemActor | MachineUserActor | DeletedCustomerActor).
- `ExPlain.PageInfo`, `ExPlain.DateTime`, `ExPlain.Error` — shared types.
- `ExPlain.Components` — builders for `ComponentInput` maps used in thread/event mutations.

### Input convention

All domain functions accept snake_case atom-keyed maps. `camelize_keys/1` recursively converts them to camelCase string keys before sending as GraphQL variables.

### Error handling

Mutation errors from Plain (`data.mutationName.error`) are checked in each domain function via `check_mutation_error/1` and returned as `{:error, %ExPlain.Error{type: :mutation_error}}`.

### Webhook requests

`ExPlain.Webhooks.verify/4` checks requests that Plain sends to the user's app. It makes no API call, so it takes no client. Failures are returned as `{:error, %ExPlain.Error{type: :invalid_webhook}}`.

### Testing

`Req.Test` is used for network stubbing. Pass `plug: {Req.Test, MyStubName}` when constructing the client. See `test/ex_plain/customers_test.exs` for the pattern.

### Schema and TypeScript SDK reference

Plain publishes its [GraphQL schema](https://core-api.uk.plain.com/graphql/v1/schema.graphql). Check it when adding operations, changing field selections or documenting inputs.

The official TypeScript SDK is generated from the same schema and lives at [team-plain/sdk](https://github.com/team-plain/sdk). `packages/graphql` holds the API client and `packages/webhooks` holds webhook parsing and signature checks.

# Calls every function that sends a request and saves the requests as JSON.
# Nothing is sent to Plain: a stub answers each request.
#
# Usage: MIX_ENV=test mix run scripts/schema/capture.exs requests.json

alias ExPlain.{
  Companies,
  Components,
  CustomerGroups,
  Customers,
  Events,
  Labels,
  Tenants,
  Threads,
  Tiers,
  Users,
  Webhooks
}

[output] = System.argv()
caller = self()

stub = fn conn ->
  send(caller, {:request, conn |> Req.Test.raw_body() |> Jason.decode!()})
  conn |> Plug.Conn.put_status(400) |> Req.Test.json(%{})
end

client = ExPlain.new(api_key: "unused", plug: stub)

components =
  [
    Components.text("text"),
    Components.divider(),
    Components.link_button("label", "https://example.com"),
    Components.copy_button("value", tooltip: "tooltip"),
    Components.badge("label"),
    Components.row(main_content: [Components.text("a")], aside_content: [Components.text("b")]),
    Components.container([Components.text("text")])
  ] ++
    for(size <- [:s, :m, :l], do: Components.plain_text("text", size: size)) ++
    for(
      color <- [:normal, :muted, :success, :warning, :error],
      do: Components.plain_text("text", color: color)
    ) ++
    for(color <- [:green, :yellow, :red, :blue, :grey], do: Components.badge("x", color: color)) ++
    for(size <- [:xs, :s, :m, :l, :xl], do: Components.spacer(size)) ++
    for(size <- [:xs, :s, :m, :l, :xl], do: Components.divider(spacing_size: size))

customer = %{customer_id: "c_1"}
tenants = %{customer_identifier: customer, tenant_identifiers: [%{external_id: "acme"}]}
groups = %{customer_id: "c_1", customer_group_identifiers: [%{customer_group_key: "vip"}]}
tier = %{external_id: "enterprise"}
company = %{company_domain_name: "example.com"}

calls = [
  fn -> Companies.list(client, first: 1) end,
  fn -> Companies.search(client, %{term: "acme"}) end,
  fn ->
    Companies.upsert(client, %{identifier: company, name: "A", domain_name: "example.com"})
  end,
  fn -> Companies.update_tier(client, %{company_identifier: company, tier_identifier: tier}) end,
  fn -> CustomerGroups.list(client) end,
  fn -> CustomerGroups.get_by_id(client, "cg_1") end,
  fn -> Customers.list(client, first: 1, after: "cursor") end,
  fn -> Customers.get_by_id(client, "c_1") end,
  fn -> Customers.get_by_email(client, "alice@example.com") end,
  fn -> Customers.get_by_external_id(client, "1") end,
  fn ->
    Customers.upsert(client, %{
      identifier: %{email_address: "alice@example.com"},
      on_create: %{email: %{email: "alice@example.com", is_verified: true}, full_name: "Alice"},
      on_update: %{full_name: %{value: "Alice"}}
    })
  end,
  fn -> Customers.delete(client, "c_1") end,
  fn -> Customers.update_company(client, %{customer_id: "c_1", company_identifier: company}) end,
  fn -> Customers.add_to_customer_groups(client, groups) end,
  fn -> Customers.remove_from_customer_groups(client, groups) end,
  fn ->
    Events.create_customer_event(client, %{
      customer_identifier: customer,
      title: "Title",
      components: components
    })
  end,
  fn ->
    Events.create_thread_event(client, %{
      thread_id: "th_1",
      title: "Title",
      components: components
    })
  end,
  fn -> Labels.list(client, last: 1, before: "cursor") end,
  fn -> Labels.get_by_id(client, "lt_1") end,
  fn -> Labels.create(client, %{name: "Bug", icon: "bug", external_id: "bug"}) end,
  fn -> Labels.archive(client, "lt_1") end,
  fn -> Tenants.list(client) end,
  fn -> Tenants.get_by_id(client, "te_1") end,
  fn -> Tenants.search(client, %{term: "acme"}) end,
  fn ->
    Tenants.upsert(client, %{
      identifier: %{external_id: "acme"},
      external_id: "acme",
      name: "Acme"
    })
  end,
  fn -> Tenants.add_customer(client, tenants) end,
  fn -> Tenants.remove_customer(client, tenants) end,
  fn -> Tenants.set_customer_tenants(client, tenants) end,
  fn ->
    Tenants.update_tier(client, %{
      tenant_identifier: %{external_id: "acme"},
      tier_identifier: tier
    })
  end,
  fn -> Threads.list(client) end,
  fn -> Threads.get_by_id(client, "th_1") end,
  fn -> Threads.get_by_ref(client, "T-1") end,
  fn -> Threads.get_by_external_id(client, "c_1", "1") end,
  fn ->
    Threads.create(client, %{customer_identifier: customer, title: "Title", priority: 1})
  end,
  fn -> Threads.assign(client, "th_1", user_id: "u_1") end,
  fn -> Threads.assign(client, "th_1", machine_user_id: "mu_1") end,
  fn -> Threads.unassign(client, "th_1") end,
  fn -> Threads.change_priority(client, "th_1", 1) end,
  fn ->
    Threads.update_tenant(client, %{
      thread_id: "th_1",
      tenant_identifier: %{external_id: "acme"}
    })
  end,
  fn -> Threads.mark_as_done(client, "th_1") end,
  fn -> Threads.snooze(client, "th_1", 3600) end,
  fn -> Threads.mark_as_todo(client, "th_1") end,
  fn -> Threads.reply(client, %{thread_id: "th_1", text_content: "Hi"}) end,
  fn -> Threads.send_chat(client, %{customer_id: "c_1", text: "Hi"}) end,
  fn ->
    Threads.send_customer_chat(client, %{customer_id: "c_1", thread_id: "th_1", text: "Hi"})
  end,
  fn ->
    Threads.send_email(client, %{customer_id: "c_1", subject: "Subject", text_content: "Hi"})
  end,
  fn ->
    Threads.reply_to_email(client, %{in_reply_to_email_id: "em_1", text_content: "Hi"})
  end,
  fn ->
    Threads.create_note(client, %{customer_id: "c_1", thread_id: "th_1", markdown: "Hi"})
  end,
  fn -> Threads.add_labels(client, "th_1", ["lt_1"]) end,
  fn -> Threads.remove_labels(client, ["l_1"]) end,
  fn ->
    Threads.upsert_field(client, %{
      identifier: %{thread_id: "th_1", key: "order_id"},
      type: "STRING",
      string_value: "1"
    })
  end,
  fn -> Threads.delete_field(client, "th_1", "order_id") end,
  fn -> Tiers.list(client) end,
  fn -> Tiers.get_by_id(client, "tier_1") end,
  fn ->
    Tiers.add_members(client, %{
      tier_identifier: tier,
      member_identifiers: [%{tenant_id: "te_1"}, %{company_id: "co_1"}]
    })
  end,
  fn -> Tiers.remove_members(client, %{member_identifiers: [%{tenant_id: "te_1"}]}) end,
  fn -> Users.get_by_id(client, "u_1") end,
  fn -> Users.get_by_email(client, "bob@example.com") end,
  fn -> Webhooks.list(client) end,
  fn -> Webhooks.get_by_id(client, "wh_1") end,
  fn ->
    Webhooks.create(client, %{
      url: "https://example.com",
      description: "Description",
      is_enabled: true,
      event_subscriptions: [%{event_type: "thread.thread_created"}]
    })
  end,
  fn ->
    Webhooks.update(client, %{webhook_target_id: "wh_1", is_enabled: %{value: false}})
  end,
  fn -> Webhooks.delete(client, "wh_1") end
]

requests =
  Enum.map(calls, fn call ->
    {:error, %ExPlain.Error{type: :bad_request}} = call.()

    receive do
      {:request, request} -> request
    after
      0 -> raise "a call sent no request"
    end
  end)

# Fail when an operation has no call above, so that new ones are always checked.
sent = MapSet.new(requests, & &1["query"])

missing =
  for {name, 0} <- ExPlain.Operations.__info__(:functions),
      apply(ExPlain.Operations, name, []) not in sent,
      do: name

if missing != [] do
  IO.puts(:stderr, "Add a call to scripts/schema/capture.exs for: #{Enum.join(missing, ", ")}")
  System.halt(1)
end

File.mkdir_p!(Path.dirname(output))
File.write!(output, Jason.encode!(requests))
IO.puts("Captured #{length(requests)} requests")

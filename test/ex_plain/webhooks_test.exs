defmodule ExPlain.WebhooksTest do
  use ExUnit.Case, async: true

  defp stub_client(stub_name) do
    ExPlain.new(api_key: "test_key", plug: {Req.Test, stub_name})
  end

  describe "list/2" do
    test "returns paginated webhook targets" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{
          "data" => %{
            "webhookTargets" => %{
              "edges" => [%{"node" => webhook_fixture()}],
              "pageInfo" => page_info_fixture()
            }
          }
        })
      end)

      assert {:ok, %{nodes: [%ExPlain.Webhooks.WebhookTarget{id: "wh_01"}]}} =
               ExPlain.Webhooks.list(stub_client(__MODULE__))
    end
  end

  describe "get_by_id/2" do
    test "returns webhook when found" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{"data" => %{"webhookTarget" => webhook_fixture()}})
      end)

      assert {:ok, %ExPlain.Webhooks.WebhookTarget{id: "wh_01"}} =
               ExPlain.Webhooks.get_by_id(stub_client(__MODULE__), "wh_01")
    end

    test "returns nil when not found" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{"data" => %{"webhookTarget" => nil}})
      end)

      assert {:ok, nil} = ExPlain.Webhooks.get_by_id(stub_client(__MODULE__), "wh_unknown")
    end

    test "defaults event_subscriptions to [] when absent" do
      target = Map.delete(webhook_fixture(), "eventSubscriptions")

      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{"data" => %{"webhookTarget" => target}})
      end)

      assert {:ok, %ExPlain.Webhooks.WebhookTarget{event_subscriptions: []}} =
               ExPlain.Webhooks.get_by_id(stub_client(__MODULE__), "wh_01")
    end
  end

  describe "create/2" do
    test "returns the created webhook target" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{
          "data" => %{
            "createWebhookTarget" => %{"webhookTarget" => webhook_fixture(), "error" => nil}
          }
        })
      end)

      assert {:ok, %ExPlain.Webhooks.WebhookTarget{id: "wh_01"}} =
               ExPlain.Webhooks.create(stub_client(__MODULE__), %{
                 url: "https://example.com/webhook",
                 event_subscriptions: [%{event_type: "thread.thread_created"}]
               })
    end
  end

  describe "update/2" do
    test "returns the updated webhook target" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{
          "data" => %{
            "updateWebhookTarget" => %{"webhookTarget" => webhook_fixture(), "error" => nil}
          }
        })
      end)

      assert {:ok, %ExPlain.Webhooks.WebhookTarget{id: "wh_01"}} =
               ExPlain.Webhooks.update(stub_client(__MODULE__), %{
                 webhook_target_id: "wh_01",
                 url: "https://example.com/webhook-v2"
               })
    end
  end

  describe "create/2 — error" do
    test "returns error on mutation failure" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{
          "data" => %{
            "createWebhookTarget" => %{
              "webhookTarget" => nil,
              "error" => mutation_error_fixture()
            }
          }
        })
      end)

      assert {:error, %ExPlain.Error{type: :mutation_error}} =
               ExPlain.Webhooks.create(stub_client(__MODULE__), %{
                 url: "https://example.com/webhook",
                 event_subscriptions: [%{event_type: "thread.thread_created"}]
               })
    end
  end

  describe "delete/2" do
    test "returns :deleted on success" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{
          "data" => %{"deleteWebhookTarget" => %{"error" => nil}}
        })
      end)

      assert {:ok, :deleted} = ExPlain.Webhooks.delete(stub_client(__MODULE__), "wh_01")
    end
  end

  # ---------------------------------------------------------------------------

  defp mutation_error_fixture do
    %{"message" => "Invalid.", "type" => "VALIDATION", "code" => "validation", "fields" => []}
  end

  defp webhook_fixture do
    %{
      "id" => "wh_01",
      "url" => "https://example.com/webhook",
      "isEnabled" => true,
      "description" => nil,
      "eventSubscriptions" => [],
      "createdAt" => %{"iso8601" => "2024-01-01T00:00:00Z", "unixTimestamp" => "1704067200"},
      "createdBy" => nil,
      "updatedAt" => %{"iso8601" => "2024-01-01T00:00:00Z", "unixTimestamp" => "1704067200"},
      "updatedBy" => nil
    }
  end

  defp page_info_fixture do
    %{
      "hasNextPage" => false,
      "hasPreviousPage" => false,
      "startCursor" => "c_start",
      "endCursor" => "c_end"
    }
  end

  describe "verify/4" do
    @secret "secret"

    test "returns the event when the signature matches" do
      body = webhook_body()

      assert {:ok, %{"type" => "thread.thread_created", "payload" => %{"title" => "Café"}}} =
               ExPlain.Webhooks.verify(body, sign(body), @secret)
    end

    # The signature comes from the tests of Plain's own SDK. The error about the body
    # shows that the signature was accepted.
    test "accepts a signature made by another implementation" do
      signature = "1bff4699de4fb5202a4b1e6cefd7b5fdfb02d19a67a1eb371dd417a45b0a47df"

      assert invalid_message("hello-world", signature) == "The body is not a JSON object."
    end

    test "rejects a signature that does not match" do
      body = webhook_body()

      for signature <- [
            "",
            "signature",
            String.duplicate("0", 64),
            String.duplicate("0", 62) <> "é",
            sign(body, "other secret"),
            sign(body <> " ")
          ] do
        assert invalid_message(body, signature) == "The signature does not match."
      end
    end

    test "rejects a missing signature" do
      assert invalid_message(webhook_body(), nil) == "The signature is missing."
    end

    test "rejects requests sent too long ago or too far in the future" do
      for seconds <- [-310, 310] do
        body = webhook_body(seconds)
        assert invalid_message(body, sign(body)) =~ "within the last 300 seconds"
      end
    end

    test "accepts requests sent within the tolerance" do
      for {seconds, opts} <- [{-290, []}, {290, []}, {-3_000, [tolerance: 3_600]}] do
        body = webhook_body(seconds)
        assert {:ok, %{}} = ExPlain.Webhooks.verify(body, sign(body), @secret, opts)
      end

      body = webhook_body(-20)

      assert {:error, %ExPlain.Error{type: :invalid_webhook}} =
               ExPlain.Webhooks.verify(body, sign(body), @secret, tolerance: 10)
    end

    test "rejects a signed body without a valid time of sending" do
      for body <- [
            ~s({}),
            ~s({"webhookMetadata": null}),
            ~s({"webhookMetadata": {"webhookDeliveryAttemptTimestamp": 1}}),
            ~s({"webhookMetadata": {"webhookDeliveryAttemptTimestamp": "soon"}})
          ] do
        assert invalid_message(body, sign(body)) == "The time of sending is missing or invalid."
      end
    end

    test "rejects a signed body that is not a JSON object" do
      for body <- ["", "[]", "null"] do
        assert invalid_message(body, sign(body)) == "The body is not a JSON object."
      end
    end

    test "raises when the secret is empty" do
      body = webhook_body()

      for secret <- ["", nil] do
        assert_raise ArgumentError, ~r/webhook secret/, fn ->
          ExPlain.Webhooks.verify(body, sign(body, ""), secret)
        end
      end
    end
  end

  defp webhook_body(seconds_from_now \\ 0) do
    sent_at = DateTime.utc_now() |> DateTime.add(seconds_from_now) |> DateTime.to_iso8601()

    Jason.encode!(%{
      "id" => "pEv_01",
      "type" => "thread.thread_created",
      "payload" => %{"title" => "Café"},
      "webhookMetadata" => %{"webhookDeliveryAttemptTimestamp" => sent_at}
    })
  end

  defp sign(body, secret \\ @secret) do
    :hmac |> :crypto.mac(:sha256, secret, body) |> Base.encode16(case: :lower)
  end

  defp invalid_message(body, signature) do
    assert {:error, %ExPlain.Error{type: :invalid_webhook, message: message}} =
             ExPlain.Webhooks.verify(body, signature, @secret)

    message
  end
end

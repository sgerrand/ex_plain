defmodule ExPlainTest do
  use ExUnit.Case

  test "new/1 builds a client with required api_key" do
    client = ExPlain.new(api_key: "test_key")
    assert %ExPlain.Client{} = client
  end

  test "new/1 raises if api_key is missing" do
    assert_raise KeyError, fn -> ExPlain.new([]) end
  end

  describe "new/1 endpoint" do
    test "is the UK one by default" do
      assert request_url([]) == "https://core-api.uk.plain.com/graphql/v1"
    end

    test "follows the region" do
      assert request_url(region: :uk) == "https://core-api.uk.plain.com/graphql/v1"
      assert request_url(region: :us) == "https://core-api.us.plain.com/graphql/v1"
    end

    test "can be set with base_url" do
      assert request_url(base_url: "https://example.com/graphql") == "https://example.com/graphql"
    end

    test "rejects an unknown region" do
      for region <- [:eu, "us", nil] do
        assert_raise ArgumentError, ~r/expected :region to be :uk or :us/, fn ->
          ExPlain.new(api_key: "test_key", region: region)
        end
      end
    end

    test "rejects region together with base_url" do
      assert_raise ArgumentError, ~r/cannot be used together/, fn ->
        ExPlain.new(api_key: "test_key", region: :us, base_url: "https://example.com")
      end
    end
  end

  # The URL that a client created with these options sends its requests to.
  defp request_url(opts) do
    test_pid = self()

    plug = fn conn ->
      send(test_pid, {:url, Plug.Conn.request_url(conn)})
      Req.Test.json(conn, %{"data" => %{}})
    end

    client = ExPlain.new([api_key: "test_key", plug: plug] ++ opts)
    assert {:ok, %{}} = ExPlain.Client.execute(client, "query { me }")
    assert_received {:url, url}
    url
  end
end

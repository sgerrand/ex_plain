defmodule ExPlain.ClientTest do
  use ExUnit.Case, async: true

  defp stub_client(stub_name) do
    ExPlain.new(api_key: "test_key", plug: {Req.Test, stub_name})
  end

  defp retry_client(retries) do
    ExPlain.new(
      api_key: "test_key",
      plug: {Req.Test, __MODULE__},
      rate_limit_retries: retries
    )
  end

  defp stub_rate_limit(headers) do
    test_pid = self()

    Req.Test.stub(__MODULE__, fn conn ->
      send(test_pid, :request)
      rate_limit(conn, headers)
    end)
  end

  defp rate_limit(conn, headers) do
    conn
    |> Plug.Conn.merge_resp_headers(headers)
    |> Plug.Conn.put_status(429)
    |> Req.Test.json(%{"errors" => [%{"message" => "Rate limit exceeded"}]})
  end

  defp request_count(count \\ 0) do
    receive do
      :request -> request_count(count + 1)
    after
      0 -> count
    end
  end

  describe "execute/3 HTTP error responses" do
    test "returns forbidden error on 401" do
      Req.Test.stub(__MODULE__, fn conn ->
        Plug.Conn.send_resp(conn, 401, "Unauthorized")
      end)

      assert {:error, %ExPlain.Error{type: :forbidden}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
    end

    test "returns forbidden error on 403" do
      Req.Test.stub(__MODULE__, fn conn ->
        Plug.Conn.send_resp(conn, 403, "Forbidden")
      end)

      assert {:error, %ExPlain.Error{type: :forbidden}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
    end

    test "returns bad_request error on 400 with error message" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{
          "errors" => [%{"message" => "Unknown field 'foo'"}]
        })
        |> Map.put(:status, 400)
      end)

      assert {:error, %ExPlain.Error{type: :bad_request, message: "Unknown field 'foo'"}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { foo }")
    end

    test "returns bad_request with fallback message when body has no errors" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{})
        |> Map.put(:status, 400)
      end)

      assert {:error, %ExPlain.Error{type: :bad_request}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { foo }")
    end

    test "returns internal_server_error on 500" do
      Req.Test.stub(__MODULE__, fn conn ->
        Plug.Conn.send_resp(conn, 500, "Server Error")
      end)

      assert {:error, %ExPlain.Error{type: :internal_server_error}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
    end

    test "returns bad_request when a 400 body is not JSON" do
      Req.Test.stub(__MODULE__, fn conn ->
        Plug.Conn.send_resp(conn, 400, "Bad Request")
      end)

      assert {:error, %ExPlain.Error{type: :bad_request}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
    end

    test "returns internal_server_error on gateway errors" do
      for status <- [502, 503, 504] do
        Req.Test.stub(__MODULE__, fn conn ->
          Plug.Conn.send_resp(conn, status, "<html></html>")
        end)

        assert {:error, %ExPlain.Error{type: :internal_server_error}} =
                 ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
      end
    end

    test "returns unknown error when a 200 body is not a GraphQL response" do
      Req.Test.stub(__MODULE__, fn conn ->
        Plug.Conn.send_resp(conn, 200, "<html></html>")
      end)

      assert {:error, %ExPlain.Error{type: :unknown}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
    end

    test "returns graphql_error when response contains errors array" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{
          "errors" => [%{"message" => "Not authorised to access this resource"}]
        })
      end)

      assert {:error,
              %ExPlain.Error{
                type: :graphql_error,
                message: "Not authorised to access this resource"
              }} = ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
    end
  end

  describe "execute/3 when rate limited" do
    test "returns the message and the seconds to wait" do
      stub_rate_limit([{"retry-after", "12"}])

      assert {:error,
              %ExPlain.Error{type: :rate_limited, message: "Rate limit exceeded", retry_after: 12}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")

      assert request_count() == 1
    end

    test "leaves retry_after empty when the header is missing or not a number of seconds" do
      for headers <- [[], [{"retry-after", "soon"}], [{"retry-after", "-1"}]] do
        stub_rate_limit(headers)

        assert {:error, %ExPlain.Error{type: :rate_limited, retry_after: nil}} =
                 ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
      end
    end

    test "has a fallback message when the body is not JSON" do
      Req.Test.stub(__MODULE__, &Plug.Conn.send_resp(&1, 429, "Too Many Requests"))

      assert {:error, %ExPlain.Error{type: :rate_limited, message: "Rate limit exceeded."}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
    end
  end

  describe "execute/3 with rate_limit_retries" do
    @describetag :capture_log

    test "retries and returns the result" do
      Req.Test.expect(__MODULE__, &rate_limit(&1, [{"retry-after", "0"}]))
      Req.Test.expect(__MODULE__, &Req.Test.json(&1, %{"data" => %{"me" => "u_1"}}))

      assert {:ok, %{"me" => "u_1"}} = ExPlain.Client.execute(retry_client(1), "query { me }")
      Req.Test.verify!(__MODULE__)
    end

    test "returns the error once the retries run out" do
      stub_rate_limit([{"retry-after", "0"}])

      assert {:error, %ExPlain.Error{type: :rate_limited, retry_after: 0}} =
               ExPlain.Client.execute(retry_client(1), "query { me }")

      assert request_count() == 2
    end

    test "does not retry when Plain gives no time to wait" do
      stub_rate_limit([])

      assert {:error, %ExPlain.Error{type: :rate_limited}} =
               ExPlain.Client.execute(retry_client(3), "query { me }")

      assert request_count() == 1
    end

    test "does not retry when set to 0" do
      stub_rate_limit([{"retry-after", "0"}])

      assert {:error, %ExPlain.Error{type: :rate_limited}} =
               ExPlain.Client.execute(retry_client(0), "query { me }")

      assert request_count() == 1
    end

    test "does not retry other errors" do
      test_pid = self()

      Req.Test.stub(__MODULE__, fn conn ->
        send(test_pid, :request)
        Plug.Conn.send_resp(conn, 503, "")
      end)

      assert {:error, %ExPlain.Error{type: :internal_server_error}} =
               ExPlain.Client.execute(retry_client(3), "query { me }")

      assert request_count() == 1
    end

    test "rejects invalid values" do
      for value <- [-1, 1.5, nil, true] do
        assert_raise ArgumentError, ~r/non-negative integer/, fn -> retry_client(value) end
      end
    end

    test "rejects Req's own retry options, even when set to 0" do
      for retries <- [0, 1], option <- [retry: :transient, retry_delay: 1, max_retries: 1] do
        assert_raise ArgumentError, ~r/cannot be used together/, fn ->
          ExPlain.new([api_key: "test_key", rate_limit_retries: retries] ++ [option])
        end
      end
    end

    test "leaves Req's own retry options alone when not set" do
      stub_rate_limit([])

      client =
        ExPlain.new(
          api_key: "test_key",
          plug: {Req.Test, __MODULE__},
          retry: :transient,
          retry_delay: 1,
          max_retries: 1
        )

      assert {:error, %ExPlain.Error{type: :rate_limited}} =
               ExPlain.Client.execute(client, "query { me }")

      assert request_count() == 2
    end
  end

  describe "execute/3 network errors" do
    test "returns unknown error on transport error" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.transport_error(conn, :econnrefused)
      end)

      assert {:error, %ExPlain.Error{type: :unknown}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { me }")
    end
  end

  describe "Client.new/2 default base_url" do
    test "builds a client with default extra_req_opts" do
      assert %ExPlain.Client{} = ExPlain.Client.new("key", "http://localhost")
    end
  end

  describe "execute/3 success" do
    test "returns data map on 200" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{"data" => %{"me" => %{"id" => "usr_01"}}})
      end)

      assert {:ok, %{"me" => %{"id" => "usr_01"}}} =
               ExPlain.Client.execute(stub_client(__MODULE__), "query { me { id } }")
    end
  end
end

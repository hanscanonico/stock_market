# frozen_string_literal: true

require "rails_helper"
require "socket"

RSpec.describe Funnel::CaptureService do
  let(:event) do
    { event: "signed_up", distinct_id: "42", properties: { "plan" => "free" },
      timestamp: "2026-11-01T10:00:00.000000Z", uuid: "0192f0a0-0000-7000-8000-000000000001" }
  end

  # One real socket instead of a stubbed Net::HTTP, so the assertions see what PostHog would receive.
  def with_posthog_responding(status)
    server = TCPServer.new("127.0.0.1", 0)
    request = {}
    thread = Thread.new do
      client = server.accept
      request[:line] = client.gets
      headers = {}
      while (line = client.gets) && line != "\r\n"
        name, value = line.chomp.split(": ", 2)
        headers[name.downcase] = value
      end
      request[:headers] = headers
      request[:body] = client.read(headers.fetch("content-length").to_i)
      client.write("HTTP/1.1 #{status} Status\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
      client.close
    end

    allow(PosthogSettings).to receive_messages(key: "phc_test", host: "http://127.0.0.1:#{server.addr[1]}")
    yield request
    thread.join(5)
  ensure
    thread&.kill
    server&.close
  end

  it "posts the event to the capture endpoint", :aggregate_failures do
    with_posthog_responding(200) do |request|
      described_class.call(**event)

      expect(request[:line]).to start_with("POST /i/v0/e/ ")
      expect(request[:headers]["content-type"]).to eq("application/json")
      expect(JSON.parse(request[:body])).to eq(
        "api_key" => "phc_test",
        "event" => "signed_up",
        "distinct_id" => "42",
        "timestamp" => "2026-11-01T10:00:00.000000Z",
        "uuid" => "0192f0a0-0000-7000-8000-000000000001",
        "properties" => { "plan" => "free", "$lib" => "vantage-ledger-server", "$geoip_disable" => true }
      )
    end
  end

  [429, 503].each do |status|
    context "with PostHog answering #{status}" do
      it "raises a retryable error" do
        with_posthog_responding(status) do
          expect { described_class.call(**event) }.to raise_error(described_class::RetryableError, /#{status}/)
        end
      end
    end
  end

  context "with PostHog refusing the event" do
    it "raises an error that is not retried" do
      with_posthog_responding(401) do
        expect { described_class.call(**event) }.to raise_error(described_class::RejectedError, /401/)
      end
    end
  end

  context "with PostHog unreachable" do
    it "raises a retryable error" do
      closed_port = TCPServer.open("127.0.0.1", 0).then do |server|
        server.addr[1].tap { server.close }
      end
      allow(PosthogSettings).to receive_messages(key: "phc_test", host: "http://127.0.0.1:#{closed_port}")

      expect { described_class.call(**event) }.to raise_error(described_class::RetryableError)
    end
  end
end

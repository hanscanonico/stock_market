# frozen_string_literal: true

require "rails_helper"

RSpec.describe Funnel::CaptureService do
  let(:event) do
    { event: "signed_up", distinct_id: "42", properties: { "plan" => "free" },
      timestamp: "2026-11-01T10:00:00.000000Z", uuid: "0192f0a0-0000-7000-8000-000000000001" }
  end

  def with_posthog_responding(status)
    answering_one_request(status) do |url, request|
      allow(PosthogSettings).to receive_messages(key: "phc_test", host: url)
      yield request
    end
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
      allow(PosthogSettings).to receive_messages(key: "phc_test", host: unreachable_url)

      expect { described_class.call(**event) }.to raise_error(described_class::RetryableError)
    end
  end
end

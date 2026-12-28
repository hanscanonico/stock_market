# frozen_string_literal: true

require "rails_helper"

RSpec.describe PosthogSettings do
  describe ".browser_hosts" do
    def hosts_with(address)
      allow(described_class).to receive_messages(key: "phc_test", host: address)
      described_class.browser_hosts
    end

    it "takes the host alone from the setting, and leaves out what isn't an address", :aggregate_failures do
      expect(hosts_with("https://proxy.example/ingest")).to eq(["https://proxy.example", "https://*.posthog.com"])
      expect(hosts_with(" proxy.example")).to eq(["https://*.posthog.com"])
    end

    it "is empty without a key" do
      expect(described_class.browser_hosts).to eq([])
    end
  end
end

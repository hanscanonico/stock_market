# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::ImpersonatedHttpService do
  describe "#get" do
    it "refuses to make a request under RAILS_ENV=test" do
      expect { described_class.new.get("https://query2.finance.yahoo.com/v8/finance/chart/AAPL", params: {}) }
        .to raise_error(described_class::RefusedError, /RAILS_ENV=test/)
    end
  end

  describe ".library_version" do
    it "loads the bundled libcurl-impersonate without making a request" do
      expect(described_class.library_version).to include("IMPERSONATE")
    end
  end
end

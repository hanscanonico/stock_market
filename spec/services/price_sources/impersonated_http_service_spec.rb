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
    # The gem bundles no build for every platform (none for aarch64-linux); CI's Linux must load one.
    it "loads the bundled libcurl-impersonate without making a request" do
      version = begin
        described_class.library_version
      rescue LoadError => e
        raise if ENV["CI"]

        skip "no libcurl-impersonate on #{RUBY_PLATFORM}: #{e.message}"
      end
      expect(version).to include("IMPERSONATE")
    end
  end
end

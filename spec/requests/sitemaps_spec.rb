# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sitemap" do
  include ActiveSupport::Testing::TimeHelpers

  before { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  it "serves the sitemap as XML with no file on disk" do
    get "/sitemap.xml"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/xml")
    expect(response.body).to include("https://vantage-ledger.com/instruments/AAPL")
    expect(Rails.public_path.join("sitemap.xml")).not_to exist
  end

  it "lists the whole list and the categories that have prices, in both languages", :aggregate_failures do
    create(:stock_value, asset: Asset.find_by_symbol("AAPL"))
    get "/sitemap.xml"

    addresses = Nokogiri::XML(response.body).remove_namespaces!.xpath("//url/loc").map(&:text)
    expect(addresses).to include("https://vantage-ledger.com/instruments", "https://vantage-ledger.com/fr/instruments",
                                 "https://vantage-ledger.com/instruments?category=stock",
                                 "https://vantage-ledger.com/fr/instruments?category=stock")
    expect(addresses.grep(/category=etf/)).to be_empty
  end

  it "answers the HEAD request a crawler or curl -I sends" do
    head "/sitemap.xml"

    expect(response).to have_http_status(:ok)
  end

  it "serves a crawler whose user agent looks like an outdated browser" do
    get "/sitemap.xml", headers: { "User-Agent" => "Mozilla/5.0 (X11; Linux x86_64) Chrome/80.0.3987.0 Safari/537.36" }

    expect(response).to have_http_status(:ok)
  end

  it "sets no session cookie" do
    get "/sitemap.xml"

    expect(response.headers["Set-Cookie"]).to be_nil
  end

  context "with a working cache" do
    let(:memory_cache) { ActiveSupport::Cache::MemoryStore.new }

    before do
      allow(Rails).to receive(:cache).and_return(memory_cache)
      get "/sitemap.xml"
      create(:stock, symbol: "MSFT", name: "Microsoft Corp.")
    end

    it "replays the cached document within a day" do
      get "/sitemap.xml"

      expect(response.body).not_to include("/instruments/MSFT")
    end

    it "rebuilds the document after a day" do
      travel 25.hours do
        get "/sitemap.xml"

        expect(response.body).to include("/instruments/MSFT")
      end
    end

    it "rebuilds the document after the cache loses it" do
      memory_cache.clear

      get "/sitemap.xml"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("/instruments/MSFT")
    end
  end
end

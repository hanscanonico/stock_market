# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sitemaps::DocumentService do
  subject(:xml) { described_class.call }

  before do
    create(:stock, symbol: "AAPL", name: "Apple Inc.")
    create(:stock, symbol: "MSFT", name: "Microsoft Corp.")
  end

  it "includes static pages" do
    expect(xml).to include("https://vantage-ledger.com/")
    expect(xml).to include("https://vantage-ledger.com/instruments")
    expect(xml).to include("https://vantage-ledger.com/investment_simulations")
  end

  it "includes asset URLs" do
    expect(xml).to include("https://vantage-ledger.com/instruments/AAPL")
    expect(xml).to include("https://vantage-ledger.com/instruments/MSFT")
  end

  it "lists the French twin of each localized page with hreflang alternates" do
    doc = Nokogiri::XML(xml)
    ns = { "s" => "http://www.sitemaps.org/schemas/sitemap/0.9", "xhtml" => "http://www.w3.org/1999/xhtml" }
    alternates = lambda do |loc|
      doc.xpath("//s:url[s:loc='#{loc}']/xhtml:link[@rel='alternate']", ns).to_h { |l| [l["hreflang"], l["href"]] }
    end
    cluster = { "en" => "https://vantage-ledger.com/instruments/AAPL",
                "fr" => "https://vantage-ledger.com/fr/instruments/AAPL",
                "x-default" => "https://vantage-ledger.com/instruments/AAPL" }

    expect(alternates.call("https://vantage-ledger.com/instruments/AAPL")).to eq(cluster)
    expect(alternates.call("https://vantage-ledger.com/fr/instruments/AAPL")).to eq(cluster)
    expect(alternates.call("https://vantage-ledger.com/fr")).to include("en" => "https://vantage-ledger.com/")
    expect(doc.xpath("//s:url[s:loc='https://vantage-ledger.com/articles']/xhtml:link", ns)).to be_empty
  end

  it "generates valid XML with urlset root" do
    expect(xml).to include('xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"')
    expect(xml).to include("<urlset")
    expect(xml).to include("</urlset>")
  end

  it "URL-encodes symbols with special characters" do
    create(:foreign_exchange, symbol: "USD/EUR", name: "US Dollar to Euro")

    expect(xml).to include("USD%2FEUR")
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::Examples" do
  before { create(:arena_backtest, :example, example_key: "golden_cross") }

  it "is open to search engines, with one address per language", :aggregate_failures do
    ["/alpha-arena/examples/golden-cross", "/fr/alpha-arena/examples/golden-cross"].each do |path|
      get path

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("link[rel=canonical]")["href"]).to end_with(path)
      expect(response.body).not_to include('content="noindex')
      expect(response.parsed_body.at_css("title").text).to include("2025-2025")
    end
  end

  it "answers 404 for an unknown strategy and for one without a result", :aggregate_failures do
    ["/alpha-arena/examples/moon-shot", "/alpha-arena/examples/breakout", "/alpha-arena/examples/golden_cross"].each do |path|
      get path

      expect(response).to have_http_status(:not_found)
    end
  end

  it "is in the sitemap with the last day of its prices, unlike a strategy without a result", :aggregate_failures do
    get "/sitemap.xml"

    entry = Nokogiri::XML(response.body).remove_namespaces!.xpath("//url").find do |url|
      url.at("loc").text.end_with?("/alpha-arena/examples/golden-cross")
    end
    expect(entry.at("lastmod").text).to eq("2025-04-30")
    expect(response.body).not_to include("/alpha-arena/examples/breakout")
  end
end

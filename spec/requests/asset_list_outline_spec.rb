# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The outline of the asset list, as a screen reader gives it" do
  before { create(:stock, symbol: "NVDA", name: "NVIDIA Corporation", currency: "USD", current_price: 100, current_price_date: Date.new(2026, 12, 22)) }

  def headings(path)
    get path
    response.parsed_body.css("main h1, main h2, main h3, main h4, main h5").map { |heading| [heading.name, heading.text.squish] }
  end

  def current_category = response.parsed_body.css(".category-pill[aria-current=true]").map(&:text)

  it "tells more in the tab than in the heading of the whole list", :aggregate_failures do
    expect(headings("/instruments")).to eq([["h1", "Stock, ETF and crypto prices"]])
    expect(response.parsed_body.at_css("title").text).to eq("Stock, ETF, crypto and forex prices | VantageLedger")
  end

  { "/instruments?category=stock" => "Stock prices", "/instruments?category=interest_rate" => "US Treasury yields",
    "/fr/instruments?category=stock" => "Cours des actions", "/instruments?search=nvidia" => "1 result for “nvidia”" }.each do |path, name|
    it "names #{path} in its heading and in the tab", :aggregate_failures do
      expect(headings(path)).to eq([["h1", name]])
      expect(response.parsed_body.at_css("title").text).to eq("#{name} | VantageLedger")
    end
  end

  it "has a heading for each category" do
    expect(I18n.t("assets.index.headings").keys.map(&:to_s)).to contain_exactly("all", *Asset::CATEGORIES)
  end

  it "says what a search finds, and offers a close name for one that finds nothing", :aggregate_failures do
    expect(headings("/instruments?search=nvidia")).to eq([["h1", "1 result for “nvidia”"]])
    expect(headings("/instruments?search=nvidea")).to eq([["h1", "No results for “nvidea”"], ["h2", "Did you mean"]])
    expect(headings("/fr/instruments?search=qwerty")).to eq([["h1", "Aucun résultat pour « qwerty »"]])
  end

  it "leaves the title of the home page to its introduction, which members don't see", :aggregate_failures do
    expect(headings("/").count { |level, _| level == "h1" }).to eq(1)
    expect(headings("/").first.last).to start_with("Test an investing idea")
    expect(headings("/")).to include(["h2", "The most traded stocks, ETFs and crypto"])

    login_as(create(:watchlist_item).user, scope: :user)
    expect(headings("/")).to include(["h1", "Stock, ETF and crypto prices"])
  end

  it "says which category is shown", :aggregate_failures do
    get "/instruments"
    expect(current_category).to eq(["All"])

    get "/instruments?category=stock"
    expect(current_category).to eq(["Stocks"])
  end

  ["/instruments", "/instruments?sort=rises"].each do |path|
    it "ties each cell of #{path} to its column" do
      get path

      expect(response.parsed_body.css(".assets-table thead th").pluck("scope")).to have_attributes(size: 5).and all(eq("col"))
    end
  end

  it "keeps the search in the field of the header, which keeps its name", :aggregate_failures do
    ["/instruments?search=nvidia", "/fr/instruments?search=nvidia"].zip(["Search by name or symbol", "Rechercher par nom ou symbole"]) do |path, name|
      get path
      expect(response.parsed_body.at_css("#navbar-search-field").to_h).to include("value" => "nvidia", "aria-label" => name)
    end
  end
end

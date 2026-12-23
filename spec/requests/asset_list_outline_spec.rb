# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The outline of the asset list, as a screen reader gives it" do
  before { create(:stock, symbol: "NVDA", name: "NVIDIA Corporation", currency: "USD", current_price: 100, current_price_date: Date.new(2026, 12, 22)) }

  def headings(path)
    get path
    response.parsed_body.css("main h1, main h2, main h3, main h4, main h5").map { |heading| [heading.name, heading.text.squish] }
  end

  def current_category = response.parsed_body.css(".category-pill[aria-current=true]").map(&:text)

  it "starts with the title of the page, in the language of the page", :aggregate_failures do
    expect(headings("/instruments")).to eq([%w[h1 Assets]])
    expect(headings("/fr/instruments?category=stock")).to eq([%w[h1 Actifs]])
  end

  it "goes on in order for a search that finds nothing" do
    expect(headings("/instruments?search=nvidea")).to eq([%w[h1 Assets], ["h2", "No assets found"], ["h3", "Did you mean"]])
  end

  it "leaves the title of the home page to its introduction, which members don't see", :aggregate_failures do
    expect(headings("/").count { |level, _| level == "h1" }).to eq(1)
    expect(headings("/").first.last).to start_with("Get an email")

    login_as(create(:user), scope: :user)
    expect(headings("/")).to include(%w[h1 Assets])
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

      expect(response.parsed_body.css(".assets-table th").pluck("scope")).to have_attributes(size: 6).and all(eq("col"))
    end
  end

  it "names the search field, which keeps its name once filled in", :aggregate_failures do
    ["/instruments?search=nvidia", "/fr/instruments?search=nvidia"].zip(["Search for an asset by symbol or name", "Rechercher un actif par symbole ou nom"]) do |path, name|
      get path
      expect(response.parsed_body.at_css("input#search")["aria-label"]).to eq(name)
    end
  end
end

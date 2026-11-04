# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Guides on instrument pages", type: :system do
  before { driven_by(:rack_test) }

  def instrument_with_a_bar(symbol, name)
    create(:stock, symbol: symbol, name: name).tap do |asset|
      create(:stock_value, asset: asset, date: Date.current, open: 150.0, close: 155.0)
    end
  end

  it "links an instrument to the guides that discuss it" do
    instrument_with_a_bar("AAPL", "Apple Inc.")
    visit instrument_path("AAPL")

    within(".asset-guides") do
      expect(page).to have_link("How to Read Stock Charts: Candlesticks and Volume",
                                href: "/articles/how-to-read-stock-charts")
    end
  end

  it "links to the French guides in French" do
    instrument_with_a_bar("AAPL", "Apple Inc.")
    visit "/fr/instruments/AAPL"

    within(".asset-guides") do
      expect(page).to have_css("h2", text: "Guides associés")
      expect(page).to have_link(href: "/fr/articles/lire-un-graphique-boursier")
    end
  end

  it "shows no guides section for an instrument no guide discusses" do
    instrument_with_a_bar("ZZZ", "Unmentioned Corp")
    visit instrument_path("ZZZ")

    expect(page).to have_no_css(".asset-guides")
  end
end

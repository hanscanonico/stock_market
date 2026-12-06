# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What happened to a dead company", type: :system do
  before { driven_by(:rack_test) }

  def instrument_with_a_bar(symbol, name)
    create(:stock, symbol: symbol, name: name).tap do |asset|
      create(:stock_value, asset: asset, date: Date.current, open: 150.0, close: 155.0)
    end
  end

  it "tells the visitor the company went bankrupt" do
    instrument_with_a_bar("BIGGQ", "Big Lots Inc.")
    visit instrument_path("BIGGQ")

    expect(page).to have_css(".asset-fate",
                             text: "Big Lots Inc. went bankrupt in 2024. Its shares still trade over the counter.")
  end

  it "tells it in French" do
    instrument_with_a_bar("FNMA", "Fannie Mae")
    visit "/fr/instruments/FNMA"

    expect(page).to have_css(".asset-fate", text: "Fannie Mae est sous tutelle du gouvernement américain depuis 2008.")
  end

  it "shows no notice for a company still listed" do
    instrument_with_a_bar("AAPL", "Apple Inc.")
    visit instrument_path("AAPL")

    expect(page).to have_no_css(".asset-fate")
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Searching the indicator picker", :js do
  before do
    accept_cookie_consent
    stock = create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD")
    seed_asset_values(stock, [3.days.ago.to_date, 2.days.ago.to_date]) { { open: 150, close: 151 } }
  end

  it "names the dialog and its field, and writes the hint only inside the field", :aggregate_failures do
    visit "/fr/instruments/AAPL"
    click_button I18n.t("indicator_picker.add_indicator", locale: :fr)

    dialog = find("dialog[open]")
    expect(dialog.native.accessible_name).to eq(I18n.t("indicator_picker.title", locale: :fr))
    expect(dialog.find_field(type: "search").native.accessible_name).to eq("Rechercher des indicateurs...")
    expect(dialog).to have_no_text("Rechercher des indicateurs")
  end

  it "shows only the indicators that match, and all of them again once reopened", :aggregate_failures do
    visit "/instruments/AAPL"
    click_button I18n.t("indicator_picker.add_indicator")
    field = find_field("Search indicators...")
    expect { field.fill_in(with: "bollinger") }.not_to(change { field.rect.y })

    expect(page).to have_css(".indicator-picker-row", count: 1)
    expect(page).to have_css(".indicator-picker-row", text: "Bollinger Bands")

    find(".indicator-picker-close").click
    click_button I18n.t("indicator_picker.add_indicator")
    expect(page).to have_css(".indicator-picker-row", count: IndicatorConfig::REGISTRY.size)
  end
end

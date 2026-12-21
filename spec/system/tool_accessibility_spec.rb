# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Accessibility of the tool pages", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  before do
    create(:crypto, symbol: "BTC", name: "Bitcoin")
    create(:stock_value, asset: stock, date: 1.day.ago.to_date)
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
  end

  def native_select_name(id)
    expect(page).to have_css("##{id}.tomselected", visible: :all)
    find_by_id(id, visible: :all).native.accessible_name
  end

  it "names both selects behind the simulator's pickers", :aggregate_failures do
    visit investment_simulations_path

    expect(native_select_name("asset_symbol")).to eq(I18n.t("investment_simulations.form.select_asset"))
    expect(native_select_name("comparison_asset_symbol")).to eq(I18n.t("investment_simulations.form.compare_with"))
  end

  it "keeps the comparison select named after a category pill replaces it" do
    visit instrument_path(symbol: stock.symbol)
    click_button "Crypto"

    expect(page).to have_css("#compare_with option", text: "Bitcoin", visible: :all)
    expect(native_select_name("compare_with")).to eq(I18n.t("assets.show.date_filter.compare_with"))
  end

  it "marks the sign-up link of the screener notice with more than its color" do
    visit screeners_path

    link = find(".gate-notice a", text: I18n.t("gates.signup_link"))
    expect(link.style("text-decoration-line")).to eq("text-decoration-line" => "underline")
  end
end

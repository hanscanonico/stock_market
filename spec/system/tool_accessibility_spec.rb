# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Accessibility of the tool pages", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  before do
    create(:stock, symbol: "MSFT", name: "Microsoft Corp.")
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
    open_chart_settings
    click_button "Crypto"

    expect(page).to have_select("compare_with", visible: :all,
                                                options: [I18n.t("assets.show.date_filter.none"), "Bitcoin (BTC)"])
    expect(native_select_name("compare_with")).to eq(I18n.t("assets.show.date_filter.compare_with"))
  end

  it "keeps the simulator's selects named after coming back through Turbo's cache" do
    visit investment_simulations_path
    expect(page).to have_css("#asset_symbol.tomselected", visible: :all)
    within(".footer-nav") { click_link I18n.t("footer.support") }
    expect(page).to have_current_path(support_path)
    page.go_back

    expect(page).to have_current_path(investment_simulations_path)
    expect(native_select_name("asset_symbol")).to eq(I18n.t("investment_simulations.form.select_asset"))
  end

  it "names the alert form's select after a category pill replaces it" do
    login_as(create(:user, confirmed_at: Time.current), scope: :user)
    visit new_indicator_alert_path
    click_button "Crypto"

    expect(page).to have_select("indicator_alert[asset_id]", visible: :all,
                                                             options: [I18n.t("alerts.form.choose_asset"), "Bitcoin (BTC)"])
    expect(native_select_name("indicator_alert_asset_id")).to eq(I18n.t("alerts.form.asset"))
  end

  it "marks the sign-up link of the screener notice with more than its color" do
    visit screeners_path

    link = find(".gate-notice a", text: I18n.t("gates.signup_link"))
    expect(link.style("text-decoration-line")).to eq("text-decoration-line" => "underline")
  end

  it "marks a link inside a sentence with more than its color, and leaves buttons alone", :aggregate_failures do
    visit stock_alerts_path

    expect(find_link("See Pro").style("text-decoration-line")).to eq("text-decoration-line" => "underline")
    expect(find("main a.btn", match: :first).style("text-decoration-line")).to eq("text-decoration-line" => "none")
  end
end

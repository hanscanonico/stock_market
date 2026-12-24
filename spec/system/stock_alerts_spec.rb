# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The page about stock alerts" do
  before { driven_by(:rack_test) }

  def example(title) = find(".stock-alert", text: title)

  context "with a stock whose RSI fell below 30 at the last close" do
    before do
      close = 100.0
      dates = Array.new(60) { |i| Date.new(2026, 12, 18) - (59 - i) }
      seed_asset_values(create(:stock, symbol: "DROP", name: "Drop Inc."), dates) do |_date, i|
        { close: close += i == 59 ? -15.0 : (-1.0)**i }
      end
    end

    it "shows a visitor what would have fired, the email, and the way to sign up", :aggregate_failures do
      visit root_path
      within("footer") { click_link "Stock alerts" }

      expect(page).to have_current_path("/stock-alerts")
      expect(page).to have_css("nav.navbar a[href='/stock-alerts'][aria-current=page]", text: "Alerts")
      expect(page).to have_text("at the close of Dec 18, 2026")
      expect(example("RSI falls below 30")).to have_text("1 stock met it:").and have_link("DROP", href: "/instruments/DROP")
      expect(example("RSI rises above 70")).to have_text("No stock we follow met it.")
      expect(find(".sample-email")).to have_text("DROP: RSI (14) crosses below 30").and have_text("Drop Inc. (DROP)")
                                   .and have_text(/On Dec 18, 2026: Price \(close\) at 86, RSI \(14\) at \d/)
      expect(page).to have_text("A free account has 1 active alert.")

      within("main") { click_link "Create a free account", match: :first }
      expect(page).to have_current_path(new_user_registration_path)
    end

    it "speaks French", :aggregate_failures do
      visit "/fr/stock-alerts"

      expect(page).to have_css("h1", text: "Alertes bourse par e-mail")
      expect(example("Le RSI passe sous 30")).to have_text("1 action la remplissait").and have_link("DROP", href: "/fr/instruments/DROP")
    end

    it "leads to the lists of stocks past each level of the RSI", :aggregate_failures do
      visit "/stock-alerts"
      expect(page).to have_link("See the US stocks that closed above 70, at current prices", href: "/screeners/overbought-stocks")

      click_link "See the US stocks that closed below 30, at current prices"
      expect(page).to have_css("h1", text: "Oversold stocks: RSI below 30").and have_link("DROP")
    end
  end

  context "with more stocks than fit" do
    before do
      names = Array.new(14) { |i| Indicators::AlertExamplesService::Match.new(symbol: "S#{i}", name: "S", value: 20.0) }
      result = Indicators::AlertExamplesService::Result.new(session_date: Date.new(2026, 12, 18), matches: { rsi_oversold: names })
      allow(Indicators::AlertExamplesService).to receive(:call).and_return(result)
    end

    it "counts the ones it leaves out", :aggregate_failures do
      visit "/stock-alerts"

      expect(example("RSI falls below 30")).to have_text("14 stocks met it:").and have_text("and 2 more")
      expect(example("RSI falls below 30")).to have_css(".stock-alert-symbol", count: 12)
    end
  end

  context "with a close that set off none of them" do
    before do
      result = Indicators::AlertExamplesService::Result.new(session_date: Date.new(2026, 12, 18), matches: {})
      allow(Indicators::AlertExamplesService).to receive(:call).and_return(result)
    end

    it "says so and leaves out the sample email", :aggregate_failures do
      visit "/stock-alerts"

      expect(page).to have_css(".stock-alert", text: "No stock we follow met it.", count: 4)
      expect(page).to have_no_css(".sample-email")
    end
  end

  it "sends a signed-in user to the alert form", :aggregate_failures do
    login_as create(:user), scope: :user
    visit "/stock-alerts"
    expect(page).to have_css("nav.navbar a[href='/indicator_alerts']", text: "Alerts")
    within("main") { click_link "New indicator alert", match: :first }

    expect(page).to have_current_path(new_indicator_alert_path)

    visit "/stock-alerts"
    within(example("RSI falls below 30")) { click_link "Set this alert" }
    expect(page).to have_text("Filled in for you: RSI (14) crosses below 30.")
  end
end

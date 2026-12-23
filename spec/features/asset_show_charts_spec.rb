# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset Show Charts", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    dates = (24.months.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(60)
    seed_asset_values(stock, dates) { |_date, i| { close: 150.0 + (i % 10) } }
    login_as(user, scope: :user)
    visit instrument_path(symbol: stock.symbol)
  end

  it "renders the price chart, type toggles, hidden panes, and quick-select controls", :aggregate_failures do
    expect(page).to have_css("[data-controller~='stock-chart'] canvas[data-stock-chart-target='canvas']")
    container = find("[data-controller~='stock-chart']")
    expect(container["data-stock-chart-url-value"]).to eq(chart_instrument_path(stock.symbol))

    expect(page).to have_button(I18n.t("shared.chart.line"))
    expect(page).to have_button(I18n.t("shared.chart.bar"))
    expect(page).to have_button(I18n.t("shared.chart.reset_zoom"))

    expect(page).to have_css(".macd-pane[hidden]", visible: :hidden)
    expect(page).to have_css(".rsi-pane[hidden]", visible: :hidden)

    expect(page).to have_css(".quick-filters")
    expect(page).to have_css("button[data-action~='quick-select#select']")
  end

  it "marks only the chosen chart type", :aggregate_failures do
    %w[bar line].each do |type|
      click_button I18n.t("shared.chart.#{type}")
      expect(all("button.active[data-chart-type]").pluck("data-chart-type")).to eq([type])
    end
  end

  context "when a quick-select button is clicked" do
    it "fills the form with the dates of its period" do
      within("form.date-filter-form") do
        button = within(".quick-filters") { click_button "3M" }

        expect(page).to have_field("start_date", with: button["data-start-date"])
        expect(page).to have_field("end_date", with: button["data-end-date"])

        within(".quick-filters") { click_button "All" }

        expect(page).to have_field("start_date", with: "")
        expect(page).to have_field("end_date", with: "")
      end
    end
  end

  describe "no JS console errors" do
    it "loads without critical JS errors" do
      logs = page.driver.browser.logs.get(:browser)
      severe_errors = logs.select do |l|
        l.level == "SEVERE" &&
          l.message.exclude?("favicon") &&
          l.message.exclude?("Content-Security-Policy") &&
          l.message.exclude?("nonce")
      end
      expect(severe_errors).to be_empty
    rescue Selenium::WebDriver::Error::InvalidArgumentError
      skip "Browser log API not available in this Chromedriver version"
    end
  end
end

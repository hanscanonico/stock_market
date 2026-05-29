# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset Show Charts", type: :feature, js: true do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    dates = (24.months.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(60)
    dates.each_with_index { |d, i| create(:stock_value, asset: stock, date: d, close: 150.0 + (i % 10)) }
    login_as(user, scope: :user)
    visit instrument_path(symbol: stock.symbol)
  end

  describe "chart canvas rendering" do
    it "renders the main price chart canvas" do
      expect(page).to have_css("[data-controller~='stock-chart'] canvas[data-stock-chart-target='canvas']")
    end

    it "renders the chart container with chart data" do
      container = find("[data-controller~='stock-chart']")
      expect(container["data-stock-chart-data-value"]).to be_present
    end
  end

  describe "chart type buttons" do
    it "shows line and bar type toggle buttons" do
      expect(page).to have_button(I18n.t("shared.chart.line"))
      expect(page).to have_button(I18n.t("shared.chart.bar"))
    end

    it "shows reset zoom button" do
      expect(page).to have_button(I18n.t("shared.chart.reset_zoom"))
    end

    context "after clicking the bar button" do
      it "marks the bar button as active" do
        click_button I18n.t("shared.chart.bar")
        bar_btn = find("button[data-chart-type='bar']")
        expect(bar_btn[:class]).to include("active")
      end
    end
  end

  describe "MACD and RSI panes" do
    it "renders hidden MACD pane by default" do
      expect(page).to have_css(".macd-pane[hidden]", visible: :hidden)
    end

    it "renders hidden RSI pane by default" do
      expect(page).to have_css(".rsi-pane[hidden]", visible: :hidden)
    end
  end

  describe "quick-select date range buttons" do
    it "renders quick-select buttons" do
      expect(page).to have_css(".quick-filters")
      expect(page).to have_css("button[data-action~='quick-select#select']")
    end

    it "quick-select button updates the date inputs" do
      form = find("form.date-filter-form")
      original_value = form.find("input[name='start_date']").value

      first("button[data-action~='quick-select#select']").click

      new_value = find("form.date-filter-form").find("input[name='start_date']").value
      expect(new_value).not_to eq(original_value)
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

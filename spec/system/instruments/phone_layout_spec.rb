# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instrument page on a phone", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }
  let(:dates) { (66.months.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) } }

  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(stock, dates) do |_date, i|
      close = 10.0 + (290.0 * i / dates.size)
      { open: close, close: close, high: close + 1, low: close - 1 }
    end
    login_as(user, scope: :user)
  end

  # Selenium reuses one browser across examples, so the viewport and a dismissed banner must not leak.
  after do
    page.execute_script("localStorage.clear()")
    clear_emulated_width
  end

  def fits_in_chart_container?(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const container = document.querySelector(".chart-container").getBoundingClientRect()
        const box = document.querySelector("#{selector}").getBoundingClientRect()
        return box.height > 0 && box.top >= container.top && box.bottom <= container.bottom
      })()
    JS
  end

  # Elements that clip or spill their content sideways; intentional scrollers are left out.
  def horizontally_overflowing
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".site-main *")]
        .filter((el) => el.clientWidth > 0 && el.scrollWidth > el.clientWidth + 1)
        .filter((el) => !el.closest(".category-pills, .assets-table-container"))
        .map((el) => el.className || el.tagName)
    JS
  end

  def page_scroll_width
    page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
  end

  [390, 360].each do |width|
    context "with a #{width} px wide screen" do
      before { emulate_width(width) }

      it "shows the whole price chart, readable, and an indicator pane", :aggregate_failures do
        visit instrument_path(symbol: stock.symbol, rsi_periods: [14])

        expect(page).to have_css(".rsi-pane:not([hidden]) canvas", wait: 10)
        expect(price_plot_height).to be >= 200
        expect(fits_in_chart_container?(".chart-body")).to be(true)
        expect(fits_in_chart_container?(".rsi-pane")).to be(true)
      end

      it "keeps every figure inside the screen", :aggregate_failures do
        visit instrument_path(symbol: stock.symbol)

        expect(page).to have_css(".returns-value", text: "+")
        expect(horizontally_overflowing).to eq([])
        expect(page_scroll_width).to eq(0)
      end

      it "shows the banner text beside its dismiss button until it is dismissed", :aggregate_failures do
        visit instrument_path(symbol: stock.symbol)

        text = find(".seo-banner-subtitle")
        dismiss = find(".seo-banner-dismiss")
        expect(dismiss.rect.y).to eq(text.rect.y)
        expect(dismiss.rect.x).to be >= text.rect.x + text.rect.width

        dismiss.click
        expect(page).to have_no_css(".seo-banner")
      end
    end
  end

  [390, 360, 320].each do |width|
    it "fits the longest prices on a #{width} px wide screen", :aggregate_failures do
      create(:crypto, symbol: "BTC-USD", name: "Bitcoin", currency: "BRL", current_price: 167_388)
      emulate_width(width)
      visit instrument_path(symbol: "BTC-USD")

      expect(page).to have_css(".asset-price", text: "R$167,388.00")
      expect(page_scroll_width).to eq(0)
    end
  end

  context "with a 390 px wide screen" do
    before { emulate_width(390) }

    it "puts each stat label on the same row as its value" do
      visit instrument_path(symbol: stock.symbol)

      label = find("dt", text: I18n.t("assets.show.stats.open"))
      value = label.find(:xpath, "following-sibling::dd")

      expect(value.rect.y).to eq(label.rect.y)
    end
  end
end

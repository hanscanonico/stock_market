# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instrument page on a phone", :js do
  include ActiveSupport::Testing::TimeHelpers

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

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def fits_in_chart_container?(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const container = document.querySelector(".chart-container").getBoundingClientRect()
        const box = document.querySelector("#{selector}").getBoundingClientRect()
        return box.height > 0 && box.top >= container.top && box.bottom <= container.bottom
      })()
    JS
  end

  # Elements that clip or spill their content sideways, except those that scroll or are for screen readers.
  def horizontally_overflowing
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".site-main *")]
        .filter((el) => el.clientWidth > 0 && el.scrollWidth > el.clientWidth + 1)
        .filter((el) => !el.closest(".category-pills, .assets-table-container, [class*='visually-hidden']"))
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

        expect(page).to have_drawn_pane("rsi")
        expect(price_plot_height).to be >= 200
        expect(fits_in_chart_container?(".chart-body")).to be(true)
        expect(fits_in_chart_container?("#indicator_rsi")).to be(true)
      end

      it "keeps every figure inside the screen", :aggregate_failures do
        visit instrument_path(symbol: stock.symbol)

        expect(page).to have_css(".returns-value", text: "+")
        expect(horizontally_overflowing).to eq([])
        expect(page_scroll_width).to eq(0)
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

  context "with two instruments compared" do
    before do
      travel_to(Date.new(2026, 12, 24))
      { "^TNX" => [15.32, 5.03], "^IRX" => [0.04, 14.33], "UP" => [1.2, 64.7], "DOWN" => [64.7, 1.2] }.each do |symbol, closes|
        asset = create(symbol.start_with?("^") ? :interest_rate : :stock, symbol: symbol)
        seed_asset_values(asset, ten_years) { |_, i| { close: closes[i] } }
      end
    end

    let(:ten_years) { [Date.new(2016, 12, 24), Date.new(2026, 12, 23)] }

    def room_beside_the_figures
      page.evaluate_script(<<~JS)
        (() => {
          const cell = document.querySelector("#return_10y").getBoundingClientRect()
          const pair = document.querySelector("#return_10y .returns-pair").getBoundingClientRect()
          return Math.min(pair.left - cell.left, cell.right - pair.right)
        })()
      JS
    end

    it "keeps both returns of a period in its cell", :aggregate_failures do
      [390, 320].product([%w[^TNX ^IRX], %w[UP DOWN]]).each do |width, (symbol, other)|
        emulate_width(width)
        visit instrument_path(symbol: symbol, compare_with: other)

        expect(page).to have_css("#return_10y .returns-value", count: 2)
        expect(room_beside_the_figures).to be >= 1
        expect(horizontally_overflowing).to eq([])
        expect(page_scroll_width).to eq(0)
      end
    end
  end

  context "with a 390 px wide screen" do
    before { emulate_width(390) }

    it "puts the previous close beside the opening, and the day's range on a row of its own", :aggregate_failures do
      visit instrument_path(symbol: stock.symbol)

      previous_close, open, range = ["Previous close", "Open", "Day's range"].map { |label| find(".key-figure", text: label).rect }
      expect(open).to have_attributes(y: previous_close.y, width: be_within(1).of(previous_close.width))
      expect(range.width).to be_within(1).of(2 * open.width)
    end
  end
end

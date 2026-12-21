# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment simulation chart on a phone", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:dates) { (2.years.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) } }

  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(stock, dates) { |_date, i| { open: 100.0 + i, close: 100.0 + i } }
  end

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def chart_fits_its_card?
    page.evaluate_script(<<~JS)
      (() => {
        const container = document.querySelector(".chart-container").getBoundingClientRect()
        const body = document.querySelector(".chart-body").getBoundingClientRect()
        return body.height > 0 && body.bottom <= container.bottom
      })()
    JS
  end

  [390, 360].each do |width|
    context "with a #{width} px wide screen" do
      before { emulate_width(width) }

      it "shows the whole growth chart inside its card, readable", :aggregate_failures do
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: 1.year.ago.to_date.to_s)

        expect(price_plot_height).to be >= 200
        expect(chart_fits_its_card?).to be(true)
      end
    end
  end
end

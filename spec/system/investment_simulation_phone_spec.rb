# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment simulation chart on a phone", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:dates) { (2.years.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) } }

  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(stock, dates) { |_date, i| { open: 100.0 + i, close: 100.0 + i } }
  end

  # Selenium reuses one browser across examples, so the viewport and a dismissed banner must not leak.
  after do
    page.execute_script("localStorage.clear()")
    clear_emulated_width
  end

  def chart_fits_its_card?
    page.evaluate_script(<<~JS)
      (() => {
        const container = document.querySelector(".chart-container").getBoundingClientRect()
        const body = document.querySelector(".chart-body").getBoundingClientRect()
        return body.height > 0 && body.bottom <= container.bottom
      })()
    JS
  end

  it "keeps each figure of the French details apart from its label, inside the card", :aggregate_failures do
    emulate_width(320)
    visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: 1.year.ago.to_date.to_s, locale: :fr)

    rows = page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".detail-row")].map((row) => {
        const [label, value] = [...row.children].map((part) => part.getBoundingClientRect())
        return { gap: value.left - label.right, overflow: row.scrollWidth - row.clientWidth }
      })
    JS
    expect(rows.size).to eq(5)
    expect(rows).to all(include("gap" => be > 8, "overflow" => be <= 0))
  end

  [390, 360].each do |width|
    context "with a #{width} px wide screen" do
      before { emulate_width(width) }

      it "shows the banner text beside its dismiss button until it is dismissed", :aggregate_failures do
        visit investment_simulations_path

        text = find(".seo-banner-subtitle")
        dismiss = find(".seo-banner-dismiss")
        expect(dismiss.rect.y).to eq(text.rect.y)
        expect(dismiss.rect.x).to be >= text.rect.x + text.rect.width

        dismiss.click
        expect(page).to have_no_css(".seo-banner")
      end

      it "shows the whole growth chart inside its card, readable", :aggregate_failures do
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: 1.year.ago.to_date.to_s)

        expect(price_plot_height).to be >= 200
        expect(chart_fits_its_card?).to be(true)
      end
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Figures on the French pages", :js do
  before do
    accept_cookie_consent
    days = [400.days.ago, 40.days.ago, 2.days.ago, 1.day.ago].map(&:to_date)
    priced(create(:index, symbol: "^BVSP", name: "Ibovespa", currency: "BRL"), days, [100_000.0, 110_000.0, 214_000.0, 205_083.45])
    priced(create(:crypto, symbol: "BTC-USD", name: "Bitcoin", currency: "USD"), days, [50_000.0, 110_000.0, 90_000.0, 87_234.5])
  end

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def priced(asset, days, closes) = seed_asset_values(asset, days) { |_date, i| { close: closes[i] } }

  # The narrowest gap between two figures side by side.
  def room_between_returns
    page.evaluate_script(<<~JS)
      Math.min(...[...document.querySelectorAll(".returns-value")].map((figure) => {
        const text = document.createRange()
        text.selectNodeContents(figure)
        return figure.closest(".returns-cell").getBoundingClientRect().width - text.getBoundingClientRect().width
      }))
    JS
  end

  it "has a comma, and the unit after the figure, in the text and on the chart", :aggregate_failures do
    visit "/fr/instruments/BTC-USD"

    expect(find(".asset-price")).to have_text(/\A87\u202F234,50[ \u00A0]\$\z/)
    expect(page).to have_css(".returns-value", text: /\A-20,70[ \u00A0]%\z/)
    price_chart_id
    expect(read_price_chart("chart.scales.y.ticks.map((tick) => tick.label)")).to all(match(/\A\d+\u202F000\u00A0\$\z/))
  end

  it "names a currency on the chart as in the text" do
    priced(create(:foreign_exchange, symbol: "EURCAD=X", currency: "CAD"), [3, 2, 1].map { it.days.ago.to_date }, [1.61, 1.63, 1.62])
    visit instrument_path("EURCAD=X", locale: :fr)

    expect(find(".asset-price")).to have_text("1,6200 C$")
    price_chart_id
    expect(read_price_chart("chart.scales.y.ticks.map((tick) => tick.label)")).to all(end_with("\u00A0C$"))
  end

  it "follows the language chosen without loading the chart's script again", :aggregate_failures do
    visit "/instruments/BTC-USD"
    price_chart_id
    expect(read_price_chart("chart.options.locale")).to eq("en-US")

    page.execute_script("Turbo.visit('/fr/instruments/BTC-USD')")
    expect(page).to have_css("html[lang=fr] .asset-price", text: ",50")
    price_chart_id
    expect(read_price_chart("chart.options.locale")).to eq("fr-FR")

    page.go_back
    expect(page).to have_css("html[lang=en] .asset-price", text: ".50")
    price_chart_id
    expect(read_price_chart("chart.options.locale")).to eq("en-US")
  end

  it "fits on the narrowest phones", :aggregate_failures do
    emulate_width(320)
    %w[BTC-USD ^BVSP].each do |symbol|
      visit instrument_path(symbol, locale: :fr)

      expect(page).to have_css(".returns-value", minimum: 3)
      expect(page_overflow).to eq(0)
      expect(room_between_returns).to be >= 3
    end
  end
end

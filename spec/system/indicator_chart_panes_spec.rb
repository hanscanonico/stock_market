# frozen_string_literal: true

require "rails_helper"

# The slower ones need more bars, and the mass index a range that changes.
bars_needed = {
  mass_index: { high_mod: 5, low_mod: 3 }, tsi: { weeks_ago: 40, count: 120 }, ultimate_oscillator: { count: 80 }
}.freeze

RSpec.describe "Indicator chart panes" do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    driven_by(:selenium_chrome_headless)
    login_as(user, scope: :user)
  end

  def seed_bars(weeks_ago: 25, count: 60, high_mod: 10, low_mod: 10)
    dates = (weeks_ago.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(count)
    seed_asset_values(stock, dates) do |_date, i|
      { close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % high_mod), low: 145.0 + (i % low_mod) }
    end
  end

  it "goes away without an error on a page whose body is gone" do
    seed_bars
    visit instrument_path(symbol: stock.symbol, rsi_periods: [14])
    expect(page).to have_drawn_pane("rsi")
    record_page_errors

    page.evaluate_async_script("document.body.remove(); setTimeout(arguments[0], 200)")

    expect(page_errors).to be_empty
  end

  IndicatorConfig::REGISTRY.each_value.select(&:paned?).each do |config|
    it "draws the #{config.abbr} pane once enabled" do
      seed_bars(**bars_needed.fetch(config.kind, {}))
      setting = config.period_free? ? { "#{config.kind}_enabled" => 1 } : { "#{config.kind}_periods" => [config.default_period] }
      visit instrument_path(symbol: stock.symbol, **setting)

      expect(page).to have_drawn_pane(config.kind)
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator pane settings", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    driven_by(:selenium_chrome_headless)

    dates = (25.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(60)
    seed_asset_values(stock, dates) do |_date, i|
      { close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % 10), low: 145.0 + (i % 10) }
    end

    login_as(user, scope: :user)
  end

  def rendered_pane(pane, **enable)
    visit instrument_path(symbol: stock.symbol, **enable)
    expect(page).to have_css(".#{pane}-pane:not([hidden]) canvas[data-paned-indicator-chart-target='canvas']")

    page.evaluate_script(<<~JS)
      (() => {
        const chart = window.Chart.getChart(document.querySelector(".#{pane}-pane canvas"))
        const y = chart.config.options.scales.y
        const gridAt = (value) => y.grid.color({ tick: { value } })
        return {
          type: chart.config.type,
          yMin: y.min ?? null,
          yMax: y.max ?? null,
          maxTicksLimit: y.ticks.maxTicksLimit ?? null,
          referenceLines: chart.data.datasets.map((d) => d.label).filter((l) => l?.startsWith("_ref")),
          gridAtZero: typeof y.grid.color === "function" ? gridAt(0) : y.grid.color,
          gridAtSeventy: typeof y.grid.color === "function" ? gridAt(70) : y.grid.color
        }
      })()
    JS
  end

  def marks_of(kind)
    canvas = find(".indicator-pane[data-pane-kind='#{kind}'] canvas") do |found|
      page.evaluate_script("Chart.getChart(arguments[0])?.height > 0", found)
    end
    page.evaluate_script("Chart.getChart(arguments[0]).scales.y.ticks.map(({ label }) => label)", canvas)
  end

  it "draws a config-less pane as an unbounded line with no reference lines" do
    expect(rendered_pane("atr", atr_periods: [14])).to include(
      "type" => "line", "yMin" => nil, "yMax" => nil, "maxTicksLimit" => 4,
      "referenceLines" => [], "gridAtZero" => "rgba(0,0,0,0.05)"
    )
    expect(marks_of("atr").size).to be > 1
  end

  it "draws a band pane with its y range and band lines" do
    expect(rendered_pane("rsi", rsi_periods: [14])).to include(
      "type" => "line", "yMin" => 0, "yMax" => 100,
      "referenceLines" => %w[_ref70 _ref30], "gridAtSeventy" => "rgba(150,150,150,0.4)"
    )
  end

  it "draws a bar pane with its zero line" do
    expect(rendered_pane("ppo", ppo_periods: [26])).to include(
      "type" => "bar", "yMin" => nil, "yMax" => nil, "referenceLines" => %w[_ref0],
      "gridAtZero" => "rgba(100,100,100,0.4)"
    )
  end

  it "labels every mark of the panes with a fixed range" do
    panes = IndicatorConfig::REGISTRY.values.select { |config| config.pane.key?("yMin") }
    enabled = panes.to_h do |config|
      config.takes_period? ? ["#{config.kind}_periods", [config.default_period]] : ["#{config.kind}_enabled", 1]
    end

    visit instrument_path(symbol: stock.symbol, **enabled)

    panes.each do |config|
      expect(marks_of(config.kind)).to eq(config.pane.fetch("yTickValues")), "#{config.kind} shows other marks"
    end
  end

  it "labels only the marks within reach on a pane whose range follows the data" do
    visit instrument_path(symbol: stock.symbol, cci_periods: [14])

    expect(marks_of("cci")).to eq([-100, 0, 100])
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator pane reorder", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    driven_by(:selenium_chrome_headless)
    dates = (52.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }
    seed_asset_values(stock, dates) { |_date, i| { close: 150.0 + (i % 17) - (i % 5), open: 150.0 } }
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  def save_indicators(*kinds)
    entries = kinds.each_with_index.map { |kind, i| { "kind" => kind, "position" => i, "params" => {} } }
    user.chart_preferences.create!(asset_id: stock.id, enabled_indicators: entries)
  end

  # Selenium's drag_to does not reliably fire HTML5 drag-and-drop; dispatch the events directly.
  def drag(handle, onto:)
    page.execute_script(<<~JS, handle, onto)
      const [handle, target] = Array.from(arguments, (selector) => document.querySelector(selector));
      const dt = new DataTransfer();
      handle.dispatchEvent(new DragEvent('dragstart', { bubbles: true, dataTransfer: dt }));
      target.dispatchEvent(new DragEvent('dragover', { bubbles: true, dataTransfer: dt }));
      target.dispatchEvent(new DragEvent('drop', { bubbles: true, dataTransfer: dt }));
      handle.dispatchEvent(new DragEvent('dragend', { bubbles: true, dataTransfer: dt }));
    JS
  end

  def drag_pane(from:, to:) = drag("#indicator-pane-#{from} .pane-drag-handle", onto: "#indicator-pane-#{to} canvas")

  def pane_order = all(".indicator-pane:not([hidden])").map { |pane| pane["data-pane-kind"] }

  def pane_lines(kind)
    page.evaluate_script(<<~JS, kind)
      ((kind) => {
        const chart = window.Chart?.getChart(document.querySelector(`#indicator-pane-${kind} canvas`))
        return chart ? chart.data.datasets.filter((d) => !d.label.startsWith("_ref")).map((d) => d.label) : []
      })(arguments[0])
    JS
  end

  def x_ranges
    page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll(".chart-body canvas, .indicator-pane:not([hidden]) canvas"), (canvas) => {
        const x = window.Chart?.getChart(canvas)?.scales.x
        return x ? [x.min, x.max] : null
      })
    JS
  end

  # Calls the price chart's own onZoomComplete, as a wheel zoom does.
  def zoom_price_chart(min, max)
    page.execute_script(<<~JS, min, max)
      const chart = #{PriceChartDatasets::CHART_JS}
      chart.zoomScale("x", { min: arguments[0], max: arguments[1] }, "none")
      chart.options.plugins.zoom.zoom.onZoomComplete({ chart })
    JS
  end

  def slide_price_chart(pixels)
    canvas = find(".chart-body canvas").native
    page.driver.browser.action.move_to(canvas).click_and_hold.move_by(pixels / 2, 0).move_by(pixels / 2, 0).release.perform
  end

  def saved_positions = user.chart_preferences.sole.reload.enabled_indicators.to_h { |e| [e["kind"], e["position"]] }

  def visit_with_panes(*kinds)
    visit instrument_path(stock.symbol)
    eventually(all(be_present)) { kinds.map { |kind| pane_lines(kind) } }
  end

  it "moves a dropped pane, saves the order and keeps it after a reload", :aggregate_failures do
    save_indicators("macd", "rsi")
    visit_with_panes("macd", "rsi")
    expect(pane_order).to eq(%w[macd rsi])
    blocks = all(".asset-block").pluck("data-block-key")

    drag_pane(from: "rsi", to: "macd")

    expect(page).to have_css(".rsi-pane:not([hidden]) + .macd-pane:not([hidden])")
    expect(all(".asset-block").pluck("data-block-key")).to eq(blocks)
    eventually(eq("rsi" => 0, "macd" => 1)) { saved_positions }

    visit_with_panes("rsi", "macd")
    expect(pane_order).to eq(%w[rsi macd])
  end

  it "keeps every pane's chart drawn after a drag", :aggregate_failures do
    save_indicators("rsi", "macd")
    visit_with_panes("rsi", "macd")
    lines = { "macd" => pane_lines("macd"), "rsi" => pane_lines("rsi") }
    record_page_errors

    drag_pane(from: "rsi", to: "macd")

    expect(page).to have_css(".macd-pane:not([hidden]) + .rsi-pane:not([hidden])")
    expect(lines.keys.index_with { |kind| pane_lines(kind) }).to eq(lines)
    expect(page_errors).to be_empty
    eventually(eq("macd" => 0, "rsi" => 1)) { saved_positions }
  end

  def drag_block(from:, to:)
    drag(".asset-block[data-block-key='#{from}'] .asset-block-handle", onto: ".asset-block[data-block-key='#{to}'] .asset-block-body")
  end

  it "keeps the panes in line with the price chart through zooms and drags" do
    save_indicators("macd", "rsi")
    visit_with_panes("macd", "rsi")
    full_range = x_ranges.first

    zoom_price_chart(100, 180)
    eventually(all(eq([100, 180]))) { x_ranges }

    drag_pane(from: "rsi", to: "macd")
    eventually(eq("rsi" => 0, "macd" => 1)) { saved_positions }
    expect(x_ranges).to all(eq([100, 180]))

    drag_block(from: "stats", to: "chart")
    eventually(be_present) { user.reload.layout_preference }
    drag_block(from: "chart", to: "chart")
    expect(x_ranges).to all(eq([100, 180]))

    drag_block(from: "chart", to: "stats")
    eventually(all(eq(full_range))) { x_ranges }
  end

  it "keeps the panes in line with the price chart after it is slid sideways", :aggregate_failures do
    save_indicators("macd", "rsi")
    visit_with_panes("macd", "rsi")
    zoom_price_chart(100, 180)
    eventually(all(eq([100, 180]))) { x_ranges }

    slide_price_chart(200)

    first_day, last_day = x_ranges.first
    expect(first_day).to be < 100
    expect(last_day - first_day).to eq(80)
    eventually(all(eq([first_day, last_day]))) { x_ranges }
  end

  it "keeps the overlays' controls in their order after a pane drag", :aggregate_failures do
    save_indicators("sma", "macd", "ema", "rsi")
    visit_with_panes("macd", "rsi")

    drag_pane(from: "rsi", to: "macd")

    expect(page).to have_css(".rsi-pane:not([hidden]) + .macd-pane:not([hidden])")
    eventually(eq("sma" => 0, "rsi" => 1, "ema" => 2, "macd" => 3)) { saved_positions }
    visit instrument_path(stock.symbol)
    frames = all("#indicator-active-panes turbo-frame", visible: :all).pluck(:id)
    expect(frames).to eq(%w[indicator_sma indicator_rsi indicator_ema indicator_macd])
  end

  it "shows an added indicator once, in line and in the same place before and after a reload" do
    save_indicators("macd")
    visit_with_panes("macd")
    zoom_price_chart(100, 180)

    click_button I18n.t("indicator_picker.add_indicator")
    within(".indicator-picker-dialog") { find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add")) }

    expect(page).to have_css(".macd-pane:not([hidden]) ~ .rsi-pane:not([hidden])")
    expect(page).to have_css("#indicator-pane-rsi", count: 1, visible: :all)
    expect(page).to have_css(".rsi-pane + #indicator-active-panes", visible: :all)
    eventually(all(eq([100, 180]))) { x_ranges }
    visit_with_panes("macd", "rsi")
    expect(pane_order).to eq(%w[macd rsi])
  end
end

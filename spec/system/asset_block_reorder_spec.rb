# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset block reorder" do
  before do
    driven_by(:selenium_chrome_headless)
    create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date, close: 155.0, open: 154.0, high: 156.0, low: 153.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date, close: 160.0, open: 159.0, high: 161.0, low: 158.0)

    login_as(user, scope: :user)
    accept_cookie_consent
  end

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  # Selenium's drag_to does not reliably fire HTML5 drag-and-drop; dispatch the events directly.
  def drag_block(from:, to:)
    page.execute_script(<<~JS, from, to)
      const [fromKey, toKey] = arguments;
      const dt = new DataTransfer();
      const handle = document.querySelector(`.asset-block[data-block-key='${fromKey}'] .asset-block-handle`);
      const target = document.querySelector(`.asset-block[data-block-key='${toKey}'] .asset-block-body`);
      handle.dispatchEvent(new DragEvent('dragstart', { bubbles: true, dataTransfer: dt }));
      target.dispatchEvent(new DragEvent('dragover', { bubbles: true, dataTransfer: dt }));
      target.dispatchEvent(new DragEvent('drop', { bubbles: true, dataTransfer: dt }));
      handle.dispatchEvent(new DragEvent('dragend', { bubbles: true, dataTransfer: dt }));
    JS
  end

  def block_order
    all(".asset-block").map { |block| block["data-block-key"] }
  end

  it "reorders blocks by drag and persists across reloads", :js do
    visit instrument_path(symbol: stock.symbol)
    expect(page).to have_css(".asset-block[data-block-key='stats']")
    original = block_order
    expect(original.index("filter")).to be < original.index("stats")

    drag_block(from: "stats", to: "filter")

    expect(page).to have_css(".asset-blocks")
    reordered = block_order
    expect(reordered.index("stats")).to be < reordered.index("filter")

    # The saved order survives a reload (rendered server-side from the preference).
    eventually(be_present) { user.reload.layout_preference }
    visit instrument_path(symbol: stock.symbol)
    persisted = block_order
    expect(persisted.index("stats")).to be < persisted.index("filter")
  end

  it "puts the dragged block in the place of the one it is dropped on, down and up", :aggregate_failures, :js do
    visit instrument_path(symbol: stock.symbol)
    expect(block_order).to eq(%w[returns filter chart stats])

    drag_block(from: "returns", to: "chart")
    eventually(eq(%w[filter chart returns comparison stats])) { user.reload.layout_preference&.block_order }
    expect(block_order).to eq(%w[filter chart returns stats])

    drag_block(from: "stats", to: "filter")
    eventually(eq(%w[stats filter chart comparison returns])) { user.reload.layout_preference.block_order }
    expect(block_order).to eq(%w[stats filter chart returns])
  end

  context "with the chart placed above the filter" do
    before do
      euro = create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
      seed_asset_values(euro, (1..3).map { |n| n.days.ago.to_date })
      user.create_layout_preference!(block_order: %w[chart filter returns comparison stats])
      user.chart_preferences.create!(
        asset_id: stock.id, enabled_indicators: [{ "kind" => "sma", "position" => 0, "params" => { "periods" => [20] } }]
      )
    end

    it "still leads from each label of the filter to its field", :aggregate_failures, :js do
      visit instrument_path(symbol: stock.symbol, start_date: 3.days.ago.to_date, end_date: 1.day.ago.to_date, display_currency: "USD")
      expect(page).to have_css(".sma-controls")
      expect(block_order.first(2)).to eq(%w[chart filter])

      { "Start Date:" => "start_date", "End Date:" => "end_date", "Display in:" => "display_currency" }.each do |label, name|
        find("label", text: label).click
        expect(page).to have_css(".date-filter-form [name='#{name}']:focus"), label
      end
    end
  end

  context "with an overlay on the price chart" do
    before do
      seed_asset_values(stock, (4..60).map { |n| n.days.ago.to_date }) { |_date, i| { close: 100.0 + i } }
      user.chart_preferences.create!(
        asset_id: stock.id, enabled_indicators: [{ "kind" => "sma", "position" => 0, "params" => { "periods" => [20] } }]
      )
    end

    it "rebuilds a dragged price chart with the overlay drawn once", :aggregate_failures, :js do
      visit instrument_path(symbol: stock.symbol)
      expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 20")
      chart_before_drag = price_chart_id
      record_page_errors

      drag_block(from: "chart", to: "filter")

      expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 20").on_a_chart_other_than(chart_before_drag)
      expect(page_errors).to be_empty
    end
  end
end

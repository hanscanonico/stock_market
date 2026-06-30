# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset block reorder", type: :system do
  before { driven_by(:selenium_chrome_headless) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date, close: 155.0, open: 154.0, high: 156.0, low: 153.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date, close: 160.0, open: 159.0, high: 161.0, low: 158.0)

    login_as(user, scope: :user)
    visit "/"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
    visit instrument_path(symbol: stock.symbol)
  end

  # Native HTML5 drag-and-drop is not reliably triggered by Selenium's drag_to,
  # so dispatch the same drag events the Stimulus controller listens for, sharing
  # a single DataTransfer across them.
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

  it "reorders blocks by drag and persists across reloads", js: true do
    expect(page).to have_css(".asset-block[data-block-key='stats']")
    original = block_order
    expect(original.index("filter")).to be < original.index("stats")

    drag_block(from: "stats", to: "filter")

    # DOM reflects the new order immediately: stats now precedes filter.
    expect(page).to have_css(".asset-blocks")
    reordered = block_order
    expect(reordered.index("stats")).to be < reordered.index("filter")

    # The saved order survives a reload (rendered server-side from the preference).
    expect(user.reload.layout_preference).to be_present
    visit instrument_path(symbol: stock.symbol)
    persisted = block_order
    expect(persisted.index("stats")).to be < persisted.index("filter")
  end
end

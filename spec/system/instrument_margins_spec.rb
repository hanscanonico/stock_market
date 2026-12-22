# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Margins of an instrument page", :js do
  before do
    accept_cookie_consent
    seed_asset_values(create(:stock, symbol: "AAPL"), (Date.new(2026, 11, 2)..Date.new(2026, 12, 18)).select(&:on_weekday?))
  end

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  # How far the outermost block of the page stays from each edge of the window.
  def margins
    page.evaluate_script(<<~JS)
      (() => {
        const blocks = [...document.querySelectorAll(".asset-detail > *")].map((block) => block.getBoundingClientRect())
          .filter((box) => box.width > 0);
        return [Math.min(...blocks.map((box) => box.left)), innerWidth - Math.max(...blocks.map((box) => box.right))];
      })()
    JS
  end

  [390, 769, 1024, 1280].each do |width|
    it "keeps the page off the window's edges at #{width} px" do
      emulate_width(width)
      visit "/instruments/AAPL"

      expect(page).to have_css("h1", text: /\S/)
      expect(margins).to eq([16, 16])
    end
  end
end

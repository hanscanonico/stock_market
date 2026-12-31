# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A link inside a sentence", :js do
  # The mark of a footnote is a known sign.
  let(:told_by_colour_alone) do
    <<~JS
      [...document.querySelectorAll("main a, .site-pitch a")].filter((link) => {
        const beside = [...link.parentElement.childNodes].filter((node) => node.nodeType === Node.TEXT_NODE && node.data.trim())
        const [own, around] = [link, link.parentElement].map((element) => getComputedStyle(element))
        return link.checkVisibility() && link.textContent !== "*" && beside.length > 0 && !own.textDecorationLine.includes("underline") &&
          own.fontWeight === around.fontWeight && own.backgroundColor === "rgba(0, 0, 0, 0)"
      }).map((link) => link.textContent)
    JS
  end

  before { accept_cookie_consent }

  %w[/ /movers /ai-assistants /stock-alerts /about /articles/rsi-indicator].each do |page_path|
    it "is told by more than its colour on #{page_path}" do
      visit page_path

      expect(page).to have_css("main")
      expect(page.evaluate_script(told_by_colour_alone)).to be_empty
    end
  end

  it "is told by more than its colour in the sources of the forecasts", :aggregate_failures do
    index = create(:index, symbol: "^GSPC")
    seed_asset_values(index, [Date.new(2025, 12, 31), Date.new(2026, 12, 31)]) { |_date, i| { close: 7_000 + i } }
    visit "/wall-street-forecasts"

    expect(page).to have_css("li a", text: "First Trust", minimum: 2)
    expect(page.evaluate_script(told_by_colour_alone)).to be_empty
  end
end

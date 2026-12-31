# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A link inside a sentence", :js do
  # Neither a line, nor a weight, nor a background. The mark of a footnote is a known sign.
  let(:told_by_colour_alone) do
    <<~JS
      [...document.querySelectorAll("main a, .site-pitch a")].filter((link) => {
        const beside = [...link.parentElement.childNodes].filter((node) => node.nodeType === Node.TEXT_NODE && node.data.trim())
        const [own, around] = [link, link.parentElement].map((element) => getComputedStyle(element))
        return link.checkVisibility() && link.textContent !== "*" && beside.length > 0 && !own.textDecorationLine.includes("underline") &&
          own.fontWeight === around.fontWeight && own.backgroundColor === around.backgroundColor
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
end

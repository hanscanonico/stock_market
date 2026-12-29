# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Lines of text on a wide screen", :js do
  let(:sentence) { "Apple designs phones and computers, and its shares trade on the Nasdaq under the symbol AAPL. " }

  # Letter by letter, as only the browser knows where it folds a text.
  def longest_line
    page.evaluate_script(<<~JS)
      (() => {
        const letter = document.createRange()
        return Math.max(...[...document.querySelectorAll("main p, .gate-notice > span")].flatMap((text) => {
          const lines = {}
          const nodes = document.createTreeWalker(text, NodeFilter.SHOW_TEXT)
          while (nodes.nextNode()) for (let at = 0; at < nodes.currentNode.length; at++) {
            letter.setStart(nodes.currentNode, at)
            letter.setEnd(nodes.currentNode, at + 1)
            const { bottom, width } = letter.getBoundingClientRect()
            if (width) lines[Math.round(bottom / 10)] = (lines[Math.round(bottom / 10)] ?? 0) + 1
          }
          return Object.values(lines)
        }))
      })()
    JS
  end

  def tops_of(css) = page.evaluate_script("[...document.querySelectorAll('#{css}')].map((it) => it.offsetTop)")

  before { create(:stock, symbol: "AAPL", name: "Apple") }

  it "are short enough to be read, in small letters and in a notice too", :aggregate_failures do
    ["/screeners/oversold-stocks", "/compare"].each do |path|
      visit path

      expect(page).to have_css("main p")
      expect(longest_line).to be_between(75, 104), path
    end
  end

  it "stand side by side for the folded paragraphs about an instrument, and one below the other on a phone", :aggregate_failures do
    create(:asset_description, asset: Asset.find_by_symbol("AAPL"), body: Array.new(3) { sentence * 5 }.join("\n\n"))
    visit instrument_path("AAPL")

    find(".asset-about summary").click
    expect(page).to have_css(".asset-more p", count: 2)
    expect(tops_of(".asset-more p").uniq.size).to eq(1)

    emulate_width(390)
    expect(tops_of(".asset-more p").uniq.size).to eq(2)
  ensure
    clear_emulated_width
  end
end

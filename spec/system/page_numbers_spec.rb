# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Page numbers", :js do
  before { 60.times { |i| create(:stock, symbol: "STK#{i}") } }

  def look(selector)
    page.evaluate_script(<<~JS)
      (({ backgroundColor, pointerEvents }) => [backgroundColor, pointerEvents])(getComputedStyle(document.querySelector("#{selector}")))
    JS
  end

  it "sets the current page and a dead arrow apart from the links", :aggregate_failures do
    visit instruments_path(items: 25)
    link, current, dead_arrow = ["a[href]", "[aria-current='page']", "[aria-label='Previous']"].map { |item| look(".pagy #{item}") }

    expect(page).to have_css(".pagy [aria-current='page']", text: "1", exact_text: true)
    expect([link, current, dead_arrow].uniq.size).to eq(3)
    expect([link, current, dead_arrow].map(&:last)).to eq(%w[auto none none])
  end
end

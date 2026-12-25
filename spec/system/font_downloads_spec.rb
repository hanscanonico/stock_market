# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Fonts a page downloads", :js do
  def fonts_of(path)
    visit path
    page.evaluate_async_script("document.fonts.ready.then(() => arguments[0]())")
    page.evaluate_script(<<~'JS')
      performance.getEntriesByType("resource").map((entry) => entry.name.match(/([\w-]+)-[0-9a-f]{8}\.woff2/)?.[1]).filter(Boolean)
    JS
  end

  it "leaves the italics to the pages that have some", :aggregate_failures do
    fonts = fonts_of("/about")

    expect(fonts).to include("inter-latin", "newsreader-latin")
    expect(fonts).not_to include("newsreader-italic-latin")
    expect(fonts_of("/users/sign_in")).to include("newsreader-italic-latin")
  end

  it "takes the rupee of the menu of currencies from the small file", :aggregate_failures do
    seed_asset_values(create(:stock, symbol: "AAPL", currency: "USD"), [2.days.ago.to_date, Date.yesterday]) { { close: 100.0 } }
    rupee = create(:foreign_exchange, symbol: "INR=X", base_currency: "USD", quote_currency: "INR", currency: "INR")
    seed_asset_values(rupee, [2.days.ago.to_date, Date.yesterday]) { { close: 85.0 } }
    fonts = fonts_of("/instruments/AAPL")

    expect(page).to have_css("option", text: "₹ INR", visible: :all)
    expect(fonts).to include("inter-currencies")
    expect(fonts).not_to include("inter-latin-ext")
  end
end

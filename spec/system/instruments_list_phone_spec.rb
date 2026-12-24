# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instruments list on a phone", :js do
  let(:user) { create(:user) }

  before do
    accept_cookie_consent
    priced(create(:stock, symbol: "CRL", name: "Charles River Laboratories International Inc."), 100.0, 123.46)
    priced(create(:index, symbol: "^BVSP", name: "Ibovespa Brasil Sao Paulo", currency: "BRL"), 200_000.0, 205_083.0)
    priced(create(:crypto, symbol: "SUI20947-USD", name: "Sui"), 1.0, 0.9856)
    priced(create(:stock, symbol: "RUN", name: "Runaway Inc."), 100.0, 323.46)
    emulate_width(360)
  end

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def priced(asset, before, close)
    seed_asset_values(asset, [Date.new(2026, 12, 17), Date.new(2026, 12, 18)]) { |_date, i| { close: [before, close][i] } }
  end

  def broken_words
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll("td.asset-table-name")].flatMap((cell) =>
        [...cell.firstChild.data.matchAll(/\\S+/g)].filter((word) => {
          const range = document.createRange();
          range.setStart(cell.firstChild, word.index);
          range.setEnd(cell.firstChild, word.index + word[0].length);
          return range.getClientRects().length > 1;
        }).map((word) => word[0]))
    JS
  end

  # The arrow is a little higher than the figure, on the same line.
  def broken_changes
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".asset-table-change :is(.positive, .negative, .unchanged)")].filter((change) =>
        change.offsetHeight > 2 * parseFloat(getComputedStyle(change).fontSize) + 6).map((change) => change.innerText)
    JS
  end

  def hidden_width
    page.evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('.assets-table-container'))")
  end

  %w[/instruments /fr/instruments].each do |path|
    it "shows the price, the day's change and the category without scrolling on #{path}", :aggregate_failures do
      visit path

      expect(page).to have_css("tr", text: "CRL").and have_css(".asset-table-change .positive", text: "+23.46%")
      expect(page).to have_css(".asset-table-symbol", text: /\ASUI20947-USD\nSui\nCrypto\z/)
      expect(page).to have_no_css(".badge").and have_no_css(".asset-table-watchlist")
      expect(hidden_width).to eq(0)
    end
  end

  it "leaves nothing off screen on a small tablet" do
    emulate_width(500)
    visit "/fr/instruments"

    expect(page).to have_css(".asset-table-change .positive", text: "+23.46%")
    expect(hidden_width).to eq(0)
  end

  context "with a signed-in user" do
    before do
      Asset.find_each { |asset| create(:watchlist_item, user: user, asset: asset) }
      login_as(user, scope: :user)
    end

    it "keeps the star in reach and the change on screen, in the list and the watchlist", :aggregate_failures do
      [320, 360].product(%w[/instruments /fr/instruments /watchlist]).each do |width, path|
        emulate_width(width)
        visit path

        expect(page).to have_css(".watchlist-toggle.active", count: 4).and have_css(".asset-table-change .positive", count: 3)
        expect(hidden_width).to eq(0)
      end
    end
  end

  it "keeps every word of a name whole on a phone held sideways", :aggregate_failures do
    emulate_width(667)
    visit "/fr/instruments"

    expect(page).to have_css("td.asset-table-name", text: "Sui")
    expect(broken_words).to be_empty
  end

  it "keeps every change on one line on a phone held sideways, in the list and the watchlist", :aggregate_failures do
    Asset.find_each { |asset| create(:watchlist_item, user: user, asset: asset) }
    login_as(user, scope: :user)

    [641, 700].product(%w[/instruments /fr/instruments /watchlist]).each do |width, path|
      emulate_width(width)
      visit path

      expect(page).to have_css(".asset-table-change .positive", text: "+223.46%")
      expect(broken_changes).to be_empty
      expect(hidden_width).to eq(0)
    end
  end

  it "keeps the category in a column of its own on a wide screen", :aggregate_failures do
    clear_emulated_width
    visit instruments_path

    expect(page).to have_css("td.asset-table-name", text: "Sui").and have_css(".badge-crypto", text: "CRYPTO")
    expect(page).to have_no_css(".asset-table-phone-details")
  end
end

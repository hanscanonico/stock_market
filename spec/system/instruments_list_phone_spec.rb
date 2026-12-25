# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instruments list on a phone", :js do
  include ActiveSupport::Testing::TimeHelpers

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

  def row_heights = page.evaluate_script("[...document.querySelectorAll('.asset-table-row')].map(row => row.offsetHeight)")

  def cut_names
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".instrument-name span")].filter((name) =>
        name.scrollWidth > name.clientWidth || name.scrollHeight > name.clientHeight).map((name) => name.innerText)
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
    it "shows the name, the price and the day's change without scrolling on #{path}", :aggregate_failures do
      visit path

      expect(page).to have_css("tr", text: "CRL").and have_css(".asset-table-change .positive", text: /\+23[.,]46/)
      expect(page).to have_css(".instrument-name", text: /\ASui\nSUI20947-USD\z/)
      expect(page).to have_no_css(".asset-table-year, .asset-table-money, .asset-table-watchlist")
      expect(hidden_width).to eq(0)
    end
  end

  it "leaves nothing off screen on a small tablet" do
    emulate_width(500)
    visit "/fr/instruments"

    expect(page).to have_css(".asset-table-change .positive", text: /\+23[.,]46/)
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

  it "fits in January too, with the closes of December", :aggregate_failures do
    travel_to(Time.utc(2027, 1, 1, 12))
    Asset.find_each { |asset| create(:watchlist_item, user: user, asset: asset) }
    login_as(user, scope: :user)

    %w[/instruments /fr/instruments /watchlist].each do |path|
      visit path
      expect(page).to have_css(".watchlist-toggle.active", count: 4)
      expect(hidden_width).to eq(0)
    end
  end

  it "writes in full, on the smallest screen and beside the star, the names that start with the same words", :aggregate_failures do
    names = { interest_rate: { "^IRX" => "Taux américain à 3 mois", "^FVX" => "Taux américain à 5 ans" },
              foreign_exchange: { "AUDCAD=X" => "Dollar australien / dollar canadien", "AUDJPY=X" => "Dollar australien / yen japonais" },
              etf: { "IJR" => "iShares Core S&P Small-Cap ETF", "ITOT" => "iShares Core S&P Total U.S. Stock Market ETF" } }
    login_as(user, scope: :user)
    emulate_width(320)

    names.each do |category, assets|
      assets.each { |symbol, name| priced(create(category, symbol: symbol, name: name), 0.93, 0.94) }
      visit "/fr/instruments?category=#{category}"

      expect(all(".instrument-name").map(&:text)).to match_array(assets.map { |symbol, name| category == :etf ? "#{symbol}\n#{name}" : "#{name}\n#{symbol}" })
      expect(cut_names).to be_empty
      expect(hidden_width).to eq(0)
    end
  end

  it "gives every row the same height on a wider screen, however long its name", :aggregate_failures do
    [667, 1000].each do |width|
      emulate_width(width)
      visit "/fr/instruments"

      expect(page).to have_css(".asset-table-row", count: 4)
      expect(row_heights.uniq.size).to eq(1)
    end
  end

  it "keeps every change on one line on a phone held sideways, in the list and the watchlist", :aggregate_failures do
    Asset.find_each { |asset| create(:watchlist_item, user: user, asset: asset) }
    login_as(user, scope: :user)

    [641, 700].product(%w[/instruments /fr/instruments /watchlist]).each do |width, path|
      emulate_width(width)
      visit path

      expect(page).to have_css(".asset-table-change .positive", text: /\+223[.,]46/)
      expect(broken_changes).to be_empty
      expect(hidden_width).to eq(0)
    end
  end

  it "adds the past year on a tablet, and the money traded on a wider screen", :aggregate_failures do
    emulate_width(800)
    visit instruments_path
    expect(page).to have_css("th", text: "1 year").and have_no_css("th", text: "Money traded")
    expect(hidden_width).to eq(0)

    emulate_width(1000)
    expect(page).to have_css("th", text: "1 year").and have_css("th", text: "Money traded")
    expect(hidden_width).to eq(0)
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A larger text size chosen in the browser", :js do
  let(:asset) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:phones) { [390, 360] }

  before do
    seed_asset_values(asset, (60.days.ago.to_date..Date.yesterday).to_a) { |_, i| { close: 100 + i } }
    accept_cookie_consent
    choose_text_size(24)
  end

  # Selenium reuses one browser across examples, so neither the size nor the viewport must leak.
  after do
    choose_text_size(16)
    clear_emulated_width
  end

  def choose_text_size(pixels)
    page.driver.browser.execute_cdp("Page.setFontSizes", fontSizes: { standard: pixels })
  end

  def sideways_overflow = evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")

  def text_size(element) = element.evaluate_script("parseFloat(getComputedStyle(this).fontSize)")

  it "enlarges the text of the page", :aggregate_failures do
    visit instrument_path("AAPL")

    expect(text_size(find("body"))).to eq(24)
    expect(text_size(find("h1"))).to eq(54)
  end

  it "folds the header into its menu where the links have no room left", :aggregate_failures do
    emulate_width(1100)
    visit instrument_path("AAPL")

    expect(page).to have_css("button[aria-label='Menu']")
    expect(page).to have_no_link("Screener")
    expect(sideways_overflow).to eq(0)
  end

  it "gives the header the height of its larger text" do
    emulate_width(390)
    visit "/articles"

    expect(find("header.navbar-bar").rect.height).to be_within(1).of(90)
  end

  it "shows one of a label's two lengths, wherever the layout folds", :aggregate_failures do
    choose_text_size(20)
    visit instrument_path("AAPL")

    { 960 => %w[hidden-desktop hidden-mobile], 961 => %w[hidden-mobile hidden-desktop] }.each do |width, (shown, hidden)|
      emulate_width(width)
      expect(page).to have_css("main .#{shown}"), "#{shown} at #{width}"
      expect(page).to have_no_css("main .#{hidden}"), "#{hidden} at #{width}"
    end
  end

  %w[/ /fr /market-dates /fr/pricing /articles /support /fr/investment_simulations /users/password/new].each do |path|
    it "keeps #{path} as wide as a phone", :aggregate_failures do
      phones.each do |width|
        emulate_width(width)
        visit path

        expect(sideways_overflow).to eq(0), "#{sideways_overflow} pixels too wide at #{width}"
      end
    end
  end

  context "with a text twice as large" do
    before { choose_text_size(32) }

    # The page itself, controls past its edge or their row's, boxes that cut their text, and titles that cut a word.
    def misfits
      evaluate_script(<<~JS)
        (() => {
          const { scrollWidth, clientWidth } = document.documentElement
          const titles = [...document.querySelectorAll("main :is(h1, h2, h3)")]
          titles.forEach((title) => { title.style.overflowWrap = "normal" })
          const edge = (part) => Math.min(clientWidth, part.parentElement.getBoundingClientRect().right + 1)
          const names = [...titles, ...document.querySelectorAll(".navbar-toggle, .date-inputs input, .home-hero-entry, .btn")]
            .filter((part) => part.getBoundingClientRect().right > edge(part) || part.scrollWidth > part.clientWidth)
            .map((part) => part.textContent.trim() || part.className)
          return scrollWidth > clientWidth ? [`${scrollWidth - clientWidth} pixels`, ...names] : names
        })()
      JS
    end

    def expect_to_fit(paths, widths = phones)
      widths.product(paths).each do |width, path|
        emulate_width(width)
        visit path
        expect([width, page.current_path, misfits]).to eq([width, path, []])
      end
    end

    it "keeps every page, its menu and its buttons on a phone's screen", :aggregate_failures do
      expect_to_fit(%w[/ /fr /instruments/AAPL /compare /stock-alerts /about /articles /articles/volume-indicators-obv-mfi-cmf
                       /support /fr/pricing /users/sign_up])
    end

    it "keeps a member's pages and forms on the screen of the narrowest phone too", :aggregate_failures do
      login_as(create(:user, :pro), scope: :user)

      expect_to_fit(%w[/watchlist /indicator_alerts /indicator_alerts/new /price_alerts/new /alpha-arena], [390, 360, 320])
    end

    it "gives each date of the chart a line of its own, inside its panel", :aggregate_failures do
      phones.each do |width|
        emulate_width(width)
        visit instrument_path("AAPL")
        open_chart_settings
        first, last = all(".date-inputs input[type=date]", count: 2).map(&:rect)
        panel = find(".date-inputs").rect

        expect(last.y).to be > first.y + first.height
        expect(first.x + first.width).to be <= panel.x + panel.width + 1
      end
    end

    it "keeps the prices of the home page whole, each off the next", :aggregate_failures do
      seed_asset_values(create(:crypto, symbol: "BTC-USD", name: "Bitcoin", currency: "USD"), [2.days.ago.to_date, Date.yesterday]) { { close: 104_321.25 } }

      { root_path => "$104,321.25", "/fr" => "104 321,25 $" }.to_a.product([390, 360, 320]).each do |(path, price), width|
        emulate_width(width)
        visit path

        expect(page).to have_css(".market-strip-price", text: price, normalize_ws: true)
        expect(lines_of(".market-strip-price")).to eq(1), "#{path} at #{width}"
        expect(overlaps(".market-strip-item > span")).to eq(0), "#{path} at #{width}"
      end
    end

    def lines_of(selector)
      evaluate_script(<<~JS)
        (() => {
          const range = document.createRange()
          range.selectNodeContents(document.querySelector("#{selector}"))
          return new Set([...range.getClientRects()].map((line) => Math.round(line.top))).size
        })()
      JS
    end
  end

  # The cells whose text sticks out over the next one.
  def overlaps(cells)
    evaluate_script(<<~JS)
      (() => {
        const edges = [...document.querySelectorAll("#{cells}")].map((cell) => {
          const range = document.createRange()
          range.selectNodeContents(cell)
          return [cell.getBoundingClientRect(), range.getBoundingClientRect()]
        })
        return edges.filter(([cell, text]) => text.right > cell.right + 1 || text.left < cell.left - 1).length
      })()
    JS
  end

  it "keeps each market of the home page off its neighbour", :aggregate_failures do
    { "^GSPC" => "S&P 500", "^IXIC" => "Nasdaq", "^DJI" => "Dow Jones" }.each do |symbol, name|
      seed_asset_values(create(:index, symbol:, name:), [2.days.ago.to_date, Date.yesterday]) { { close: 25_187.15 } }
    end
    emulate_width(360)
    visit root_path

    expect(page).to have_css(".market-strip-item", minimum: 3)
    expect(overlaps(".market-strip-item > span")).to eq(0)
  end

  it "keeps each period's return off its neighbour", :aggregate_failures do
    weeks = (6.years.ago.to_date..Date.yesterday).step(7)
    seed_asset_values(create(:stock, symbol: "MSFT", name: "Microsoft"), weeks.to_a) { |_, i| { close: 10 + (i * 5) } }

    { 24 => 360, 32 => 320 }.each do |size, width|
      choose_text_size(size)
      emulate_width(width)
      visit instrument_path("MSFT")

      expect(page).to have_css(".returns-value", minimum: 6)
      expect(overlaps(".returns-cell")).to eq(0), "at #{width} with a text of #{size}"
    end
  end

  it "keeps each rule of the plans off its values, twice as large too", :aggregate_failures do
    [20, 24, 32].product(phones).each do |size, width|
      choose_text_size(size)
      emulate_width(width)
      visit "/fr/pricing"

      expect(page).to have_css(".pricing-table", text: "Alertes actives")
      expect(overlaps(".pricing-table :is(th, td):not(:empty, :has(.visually-hidden))")).to eq(0), "at #{width} with a text of #{size}"
    end
  end

  it "keeps a member's header and the Arena's strategies as wide as a phone", :aggregate_failures do
    login_as(create(:user, :pro), scope: :user)
    emulate_width(360)

    [watchlist_path, new_arena_backtest_path].each do |path|
      visit path
      expect(sideways_overflow).to eq(0), "#{path} is #{sideways_overflow} pixels too wide"
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Live quotes", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    # Just after midnight in New York, prices a few minutes old are those of the day before.
    travel_to(Time.utc(2026, 12, 23, 17))
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: 2.days.ago.to_date)
  end

  after { clear_emulated_width }

  # The browser says so on its own once the page is looked at again.
  def come_back_to_the_page = page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

  it "replaces the daily close by the live price, then follows it", :aggregate_failures do
    visit instrument_path("AAPL")
    expect(page).to have_css(".asset-price", text: "$100.00")

    publish(live_quote("AAPL", price: 102.5))
    expect(page).to have_css(".asset-price", text: "$102.50").and have_css(".live-quote-status", text: "Live")

    travel(1.second)
    publish(live_quote("AAPL", price: 97.25))
    come_back_to_the_page
    expect(page).to have_css(".asset-price", text: "$97.25").and have_css(".asset-delta .negative", text: "▼ -$2.75 (-2.75%)")
  end

  it "names the next session of New York once this one is over" do
    publish(live_quote("AAPL"))
    visit instrument_path("AAPL")
    expect(page).to have_css(".live-quote-status", text: "Live").and have_no_text("Next session")

    travel_to(Time.utc(2026, 12, 24, 18, 1))
    publish(live_quote("AAPL", at: 1.minute.ago, closes_at: 1.minute.ago))
    come_back_to_the_page
    expect(page).to have_text("Next session: Monday, December 28 at 9:30 AM.")
  end

  it "moves the returns and the key figures with the price", :aggregate_failures do
    apple = Asset.find_by!(symbol: "AAPL")
    seed_asset_values(apple, [360, 200, 8, 1].map { |age| Date.current - age }) { |_date, i| { close: [60.0, 125.0, 80.0, 100.0][i] } }
    apple.refresh_price_cache!
    visit instrument_path("AAPL")
    expect(page).to have_css(".returns-cell", text: /1W\s+\+25\.00%/i).and have_css(".key-figures", text: "20.00% below the high")
    expect(page).to have_css(".key-figures", text: "Dec 22, 2026").and have_no_text("The last point is the current price")

    publish(live_quote("AAPL", price: 75.0, low: 74.0, high: 101.5))
    come_back_to_the_page
    expect(page).to have_css(".returns-cell", text: /1W\s+-6\.25%/i).and have_css(".key-figures", text: "40.00% below the high")
    expect(page).to have_css(".key-figures", text: "Dec 23, 2026, so far").and have_css(".key-figure", text: "$74.00")
    expect(page).to have_text("The last point is the current price")
  end

  it "stops asking once the page is left", :aggregate_failures do
    visit instrument_path("AAPL")
    expect(page).to have_css(".asset-price", text: "$100.00")
    click_link "Articles", match: :first
    expect(page).to have_no_css("#live_quote")

    expect(count_of_questions_during((LiveQuotes::InstrumentPrice::WHEN_AWAITED + 0.5).seconds)).to eq(0)
  end

  def count_of_questions_during(duration)
    questions = 0
    count = ->(*, payload) { questions += 1 if payload[:controller] == "LiveQuotesController" }
    ActiveSupport::Notifications.subscribed(count, "start_processing.action_controller") { sleep duration }
    questions
  end

  %w[/instruments/AAPL /fr/instruments/AAPL].each do |path|
    it "fits a 320 px phone at #{path}" do
      publish(live_quote("AAPL", price: 104_321.25))
      emulate_width(320)
      visit path

      expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
    end

    it "says why the chart is empty after the opening, in the chart's own room, at #{path}", :aggregate_failures do
      emulate_width(320)
      visit path
      kept = page.evaluate_script("document.querySelector('.day-chart.is-expected').offsetHeight")

      publish(live_quote("AAPL", opens_at: 5.minutes.ago))
      expect(page).to have_css(".day-chart.is-expected", text: /\S/)
      expect(page.evaluate_script("document.querySelector('.day-chart.is-expected').offsetHeight")).to eq(kept)
    end
  end

  it "keeps the place of the day's chart until it comes", :aggregate_failures do
    points = [101.0, 104.0, 102.0].each_with_index.map { |price, i| [(30 - (i * 5)).minutes.ago.to_i, price] }
    emulate_width(320)
    visit instrument_path("AAPL")
    kept = page.evaluate_script("document.querySelector('.day-chart.is-expected').offsetHeight")

    publish(live_quote("AAPL", price: 102.5, points: points))
    expect(page).to have_css(".day-chart svg")
    expect(page.evaluate_script("document.querySelector('.day-chart').offsetHeight")).to be_within(1).of(kept)
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
  end

  def day = [[20.minutes.ago.to_i, 101.0], [10.minutes.ago.to_i, 104.0], [5.minutes.ago.to_i, 103.0]]

  it "leaves aside an answer about the day that comes after the choice of five days", :aggregate_failures do
    publish(live_quote("AAPL", price: 102.5, points: day))
    LiveQuotes::WeekBoard.write(live_week("AAPL", Array.new(40) { |i| [((40 - i) * 3).hours.ago.to_i, 100.0 + i] }))
    visit instrument_path("AAPL")
    expect(page).to have_css(".asset-price", text: "$102.50")
    page.execute_script(<<~JS)
      const ask = window.fetch
      const late = (answer) => new Promise(give => setTimeout(() => { window.late = true; give(answer) }, 1000))
      // Without its signal, a request can't be cancelled.
      window.fetch = (url, options) => url.includes("period") ? ask(url, options) : ask(url, { headers: options.headers }).then(late)
    JS
    come_back_to_the_page
    click_button "5 days"
    expect(page).to have_css(".day-chart-caption", text: "First price shown")

    sleep 1.2
    expect(page.evaluate_script("window.late")).to be(true)
    expect(page).to have_css(".chart-period[aria-pressed=true]", text: "5 days", wait: 0)
  end

  it "takes a click that a refresh comes in the middle of", :aggregate_failures do
    publish(live_quote("AAPL", price: 102.5, points: day))
    visit instrument_path("AAPL")
    expect(page).to have_css(".chart-period[aria-pressed=true]", text: "1 day")
    mouse = page.driver.browser.action
    mouse.move_to(find_button("5 days").native).click_and_hold.perform

    travel(1.second)
    publish(live_quote("AAPL", price: 107.0, points: day))
    come_back_to_the_page
    expect(page).to have_css(".asset-price", text: "$107.00")
    mouse.release.perform
    expect(page).to have_css(".chart-period[aria-pressed=true]", text: "5 days")
  end

  it "shows five days of prices once asked, and goes on with them", :aggregate_failures do
    points = Array.new(40) { |i| [((40 - i) * 3).hours.ago.to_i, 100.0 + i] }
    publish(live_quote("AAPL", price: 102.5, points: day))
    emulate_width(320)
    visit instrument_path("AAPL")
    expect(page).to have_css(".chart-period[aria-pressed=true]", text: "1 day")
    height = page.evaluate_script("document.querySelector('.price-and-chart').offsetHeight")

    click_button "5 days"
    expect(page).to have_css(".chart-period[aria-pressed=true]", text: "5 days").and have_css(".day-chart.is-expected")
    LiveQuotes::WeekBoard.write(live_week("AAPL", points))
    expect(page).to have_css(".day-chart-caption", text: "First price shown")
    expect(page.evaluate_script("document.querySelector('.price-and-chart').offsetHeight")).to be_within(1).of(height)
    expect(page.evaluate_script("document.activeElement.innerText")).to eq("5 days")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)

    travel(1.second)
    publish(live_quote("AAPL", price: 107.0))
    come_back_to_the_page
    expect(page).to have_css(".asset-price", text: "$107.00").and have_css(".day-chart-caption", text: "First price shown")
    click_button "1 day"
    expect(page).to have_css(".day-chart-caption", text: "Previous close")
  end

  describe "the chart of the day" do
    let(:points) { day }

    before do
      publish(live_quote("AAPL", price: 102.5, points: points))
      visit instrument_path("AAPL")
      expect_caption("Previous close")
    end

    def expect_caption(text) = expect(page).to(have_css(".day-chart-caption", text: text))
    def reading(point) = "#{Time.zone.at(point.first).in_time_zone('America/New_York').strftime('%-I:%M %p')} · $#{format('%.2f', point.last)}"

    # The box covers the hour before now and the one after.
    def across(point) = 0.5 - ((Time.current.to_i - point.first) / 2.hours.to_f)

    def move_to(point)
      box = find(".chart-reader").native
      page.driver.browser.action.move_to(box, ((across(point) - 0.5) * box.size.width).round, 0).perform
    end

    def touch(event, target = ".chart-reader", at: points.second)
      page.execute_script(<<~JS, target, event, across(at))
        const [target, event, across] = arguments, box = document.querySelector(".chart-reader").getBoundingClientRect()
        document.querySelector(target).dispatchEvent(new PointerEvent(event, { bubbles: true, pointerType: "touch", clientX: box.left + box.width * across }))
      JS
    end

    it "gives the time and the price under the pointer, through a refresh too", :aggregate_failures do
      move_to(points.second)
      expect_caption(reading(points.second))
      expect(page).to have_css(".chart-reader-mark").and have_no_css(".day-chart-key")

      publish(live_quote("AAPL", price: 107.0, points: points))
      come_back_to_the_page
      expect(page).to have_css(".asset-price", text: "$107.00")
      expect_caption(reading(points.second))

      find("h1").hover
      expect_caption("Previous close")
      expect(page).to have_no_css(".chart-reader-mark")
    end

    it "gives those of a finger until it touches something else", :aggregate_failures do
      touch("pointerdown")
      touch("pointerleave")
      expect_caption(reading(points.second))
      expect(find(".chart-reader").style("touch-action")).to eq("touch-action" => "pan-y")

      touch("pointerdown", "h1")
      expect_caption("Previous close")
    end

    it "is read with the arrow keys, and aloud", :aggregate_failures do
      move_to(points.second)
      find("h1").hover
      find_button("5 days").send_keys(:tab)
      expect_caption("$102.50")
      page.driver.browser.action.send_keys(:arrow_left).perform
      expect_caption(reading(points.last))
      expect(page).to have_css(".chart-reader-slider[aria-label='Time and price on the chart'][aria-valuetext='#{reading(points.last)}']", visible: :all)

      page.driver.browser.action.send_keys(:tab).perform
      expect_caption("Previous close")
    end
  end

  describe "the markets above the home page" do
    before do
      %w[^GSPC ^IXIC ^DJI ^FCHI].each do |symbol|
        create(:index, symbol: symbol, currency: "USD", current_price: 24_745.98, daily_change_percent: -10.42,
                       current_price_date: Date.new(2026, 8, 28))
      end
      create(:crypto, symbol: "BTC-USD", currency: "USD", current_price: 104_321.25, daily_change_percent: 1.5,
                      current_price_date: Date.new(2026, 8, 28))
    end

    it "follow their prices, and lead to each market", :aggregate_failures do
      visit root_path
      expect(page).to have_css(".market-strip-item", text: "S&P 500\n24,745.98")

      publish(live_quote("^GSPC", price: 7_364.28, previous_close: 7_318.07))
      come_back_to_the_page
      find(".market-strip-item", text: "7,364.28").click
      expect(page).to have_css(".asset-price", text: "7,364.28")
    end

    it "leave the keyboard where it was", :aggregate_failures do
      visit root_path
      page.execute_script("document.querySelector('.market-strip-item[href$=\"BTC-USD\"]').focus()")
      publish(live_quote("BTC-USD", price: 105_000.0))
      come_back_to_the_page

      expect(page).to have_css(".market-strip-item", text: "$105,000.00")
      expect(page.evaluate_script("document.activeElement.innerText")).to start_with("Bitcoin")
    end

    {
      "to another link" => "document.querySelector('.market-strip-item[href$=\"BTC-USD\"]').focus()",
      "out of a field" => "document.activeElement.blur()"
    }.each do |where, move|
      it "let the visitor move #{where} as they come", :aggregate_failures do
        visit root_path
        find_by_id("navbar-search-field").click
        page.execute_script("document.addEventListener('turbo:before-stream-render', () => { #{move} }, { once: true })")
        publish(live_quote("BTC-USD", price: 105_000.0))
        come_back_to_the_page

        expect(page).to have_css(".market-strip-item", text: "$105,000.00")
        expect(page).to have_no_field("navbar-search-field", focused: true)
      end
    end

    %w[/ /fr].each do |path|
      it "fit a 320 px phone at #{path}", :aggregate_failures do
        publish(live_quote("^GSPC", price: 7_364.28, previous_close: 7_318.07))
        emulate_width(320)
        visit path

        expect(page).to have_css(".market-strip-item .market-strip-change", count: 4)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
        expect(page.evaluate_script(<<~JS)).to be(true)
          [...document.querySelectorAll(".market-strip-item span:not(.visually-hidden, .market-strip-state)")].every(span => {
            const range = document.createRange()
            range.selectNodeContents(span)
            return range.getBoundingClientRect().right <= span.closest("li").getBoundingClientRect().right + 1
          })
        JS
      end
    end
  end

  it "follows the prices of a list, and leaves the other rows alone", :aggregate_failures do
    create(:stock, symbol: "MSFT", name: "Microsoft", currency: "USD", current_price: 200, current_price_date: 2.days.ago.to_date)
    visit instruments_path
    expect(page).to have_css(".asset-table-row", text: "$100.00")
    expect(page).to have_css("th.asset-table-price", text: "Price\nClose").and have_no_css("td .asset-table-price-date")

    publish(live_quote("AAPL", price: 102.5), asked: %w[AAPL MSFT])
    come_back_to_the_page
    expect(page).to have_css(".asset-table-row", text: "$102.50\nLive").and have_css(".asset-table-change", text: "+2.50%")
    expect(page).to have_css(".asset-table-row", text: /\$200\.00\nClose/).and have_css("th.asset-table-price", exact_text: "Price")
  end

  it "says once above a list what its prices share, for the rows of the next answers too", :aggregate_failures do
    %w[MSFT NVDA].each { |symbol| create(:stock, symbol: symbol, currency: "USD", current_price: 200, current_price_date: 1.day.ago.to_date) }
    visit instruments_path
    expect(page).to have_css("th.asset-table-price", text: "Price\nClose")

    publish(live_quote("AAPL"), live_quote("MSFT"), live_quote("NVDA", price: 205.0))
    come_back_to_the_page
    expect(page).to have_css("thead .is-live", exact_text: "Live").and have_css("td", text: "$205.00").and have_no_css("td .asset-table-price-date")

    Rails.cache.clear
    publish(live_quote("NVDA", price: 206.0))
    come_back_to_the_page
    expect(page).to have_css("td", text: "$206.00").and have_no_css("td .asset-table-price-date").and have_css("thead .is-live")
  end

  { 1400 => "x, y", 390 => "y" }.each do |width, place|
    it "leaves a list in place as its prices close one after the other, on a screen of #{width} px", :aggregate_failures do
      cells = "[...document.querySelectorAll('.assets-table :is(th, td)')].map(cell => cell.getBoundingClientRect())"
      places = -> { page.evaluate_script("#{cells}.map(({ x, y }) => [#{place}])") }
      create(:stock, symbol: "MSFT", currency: "USD", current_price: 100, current_price_date: 2.days.ago.to_date)
      publish(live_quote("AAPL"), live_quote("MSFT"))
      emulate_width(width)
      visit instruments_path
      expect(page).to have_css("thead .is-live")
      while_open = places.call

      headers = { "AAPL" => "Price", "MSFT" => "Price\nClose Dec 23" }
      headers.each do |symbol, header|
        travel 1.minute
        publish(live_quote(symbol, closes_at: Time.current))
        come_back_to_the_page
        expect(page).to have_css("th.asset-table-price", exact_text: header)
        expect(places.call).to eq(while_open)
      end
    end
  end

  it "shows the last trade outside the session in a list, on a 320 px phone too", :aggregate_failures do
    travel_to Time.utc(2026, 12, 24, 13)
    emulate_width(320)
    visit instruments_path
    expect(page).to have_css(".asset-table-row", text: "$100.00")

    publish(live_quote("AAPL", price: 102.5, at: 16.hours.ago, opens_at: 90.minutes.from_now, closes_at: 5.hours.from_now,
                               extended: extended_hours(:before, price: 103.0, at: 1.minute.ago, closes_at: 12.hours.from_now)))
    come_back_to_the_page
    expect(page).to have_css(".asset-table-price", text: "$102.50").and have_css(".asset-table-price-date", text: "Pre-market +0.49%")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
  end

  context "with the market's movers of the day" do
    let(:weekday) { Time.current.on_weekday? ? Time.current : Time.current.prev_weekday }
    let(:movers) do
      Array.new(10) { |i| market_mover("MOVR#{i}", name: "Global Movers Holding Corporation #{i}", price: 1234.56, volume: 196_558_036, at: weekday) }
    end

    before { LiveQuotes::MoversBoard.write(market_movers(gainers: movers, losers: movers, most_traded: movers)) }

    %w[/movers /fr/movers].each do |path|
      it "fits them on a 320 px phone at #{path}", :aggregate_failures do
        emulate_width(320)
        visit path

        expect(page).to have_css("#today-most-traded tbody tr", count: 10)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
        expect(page.evaluate_script(<<~JS)).to be(true)
          [...document.querySelectorAll(".movers-today .assets-table-container")].every(box => box.scrollWidth <= box.clientWidth) &&
            [...document.querySelectorAll(".movers-today tbody .instrument-name")].every(company => company.clientWidth >= 90)
        JS
      ensure
        clear_emulated_width
      end
    end

    it "keeps their room until they come, on a computer, a tablet and a phone", :aggregate_failures do
      companies = movers.map { it.with(name: "Mover Bros. International Holdings, Inc.") }
      lists_height = "document.querySelector('.movers-today').offsetHeight"

      [1400, 800, 390, 360].each do |width|
        Rails.cache.delete(LiveQuotes::MoversBoard::KEY)
        emulate_width(width)
        visit movers_path
        expect(page).to have_css(".awaited-mover", count: 30).and have_text("Looking up the movers…")
        height = page.evaluate_script(lists_height)

        LiveQuotes::MoversBoard.write(market_movers(gainers: companies, losers: companies, most_traded: companies))
        expect(page).to have_no_css(".awaited-mover").and have_css("#today-gainers tbody tr", text: "Mover Bros.", count: 10)
        expect(page).to have_no_css(".movers-today [aria-hidden=true]")
        expect(page.evaluate_script(lists_height)).to be_within(1).of(height), "at #{width} pixels"
      end
    ensure
      clear_emulated_width
    end

    it "follows them" do
      visit movers_path
      expect(page).to have_css("#today-gainers", text: "MOVR0")

      LiveQuotes::MoversBoard.write(market_movers(gainers: [market_mover("NEWEST", at: weekday)]))
      come_back_to_the_page
      expect(page).to have_css("#today-gainers tbody tr", count: 1, text: "NEWEST")
    end
  end

  it "keeps the text somebody selected in a row that didn't change" do
    create(:stock, symbol: "MSFT", name: "Microsoft", currency: "USD", current_price: 200, current_price_date: 2.days.ago.to_date)
    publish(live_quote("AAPL", price: 101.0), live_quote("MSFT", price: 205.0))
    visit instruments_path
    page.execute_script(<<~JS)
      const price = [...document.querySelectorAll(".asset-table-price")].find(cell => cell.textContent.includes("205"))
      getSelection().selectAllChildren(price)
    JS

    travel(1.second)
    publish(live_quote("AAPL", price: 102.5), live_quote("MSFT", price: 205.0))
    come_back_to_the_page
    expect(page).to have_css(".asset-table-row", text: "$102.50")
    expect(page.evaluate_script("getSelection().toString()")).to include("$205.00")
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Scrolling to results", :js do
  include UnderTheNavbar

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let!(:other_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }

  before do
    driven_by(:selenium_chrome_headless)
    [stock, other_stock].each do |asset|
      create(:stock_value, asset: asset, date: Date.new(2024, 3, 1), close: 100.0)
      create(:stock_value, asset: asset, date: Date.new(2024, 4, 15), close: 110.0)
    end
  end

  # The page scrolls after it has loaded: wait until the card stays still in its place.
  def space_under_the_navbar(selector)
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      const deadline = Date.now() + #{(Capybara.default_max_wait_time * 1000) - 500}
      let last = -1, still = 0
      const timer = setInterval(() => {
        const space = document.querySelector("#{selector}").getBoundingClientRect().top -
                      document.querySelector(".navbar-bar").getBoundingClientRect().bottom
        still = window.scrollY === last && space >= 0 && space <= 40 ? still + 1 : 0
        last = window.scrollY
        if (still < 5 && Date.now() < deadline) return
        clearInterval(timer)
        done(space)
      }, 50)
    JS
  end

  # Read once the page has kept still for a quarter of a second.
  def scroll_position
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      let last = -1, still = 0
      const timer = setInterval(() => {
        still = window.scrollY === last ? still + 1 : 0
        last = window.scrollY
        if (still < 5) return
        clearInterval(timer)
        done(last)
      }, 50)
    JS
  end

  context "with a comparison" do
    after { clear_emulated_width }

    def compare = visit(instrument_path(symbol: stock.symbol, compare_with: other_stock.symbol))

    it "stays at the top of a page whose upper half shows the title of the chart" do
      login_as(create(:user, :pro), scope: :user)
      emulate_width(1200)
      compare

      expect(page).to have_css(".chart-container")
      expect(scroll_position).to eq(0)
    end

    it "brings the title of the chart out from under the navbar" do
      emulate_width(1200)
      compare
      page.execute_script("window.scrollTo({ top: document.querySelector('.chart-container').offsetTop - 20, behavior: 'instant' })")
      open_chart_settings
      fill_in "start_date", with: Date.new(2024, 2, 1)
      wait_for_turbo { page.execute_script("document.querySelector('.chart-container form').requestSubmit()") }

      expect(space_under_the_navbar(".chart-container")).to be_between(0, 40)
    end

    it "goes back up to the title of the chart from the settings under it" do
      compare
      page.execute_script("window.scrollTo({ top: document.body.scrollHeight, behavior: 'instant' })")
      open_chart_settings
      fill_in "start_date", with: Date.new(2024, 2, 1)
      wait_for_turbo { click_button "Apply" }

      expect(space_under_the_navbar(".chart-container")).to be_between(0, 40)
    end
  end

  it "goes back up to a chart whose dates are applied, then cleared", :aggregate_failures do
    visit instrument_path(symbol: stock.symbol)
    open_chart_settings

    [Date.new(2024, 4, 1), ""].each do |date|
      page.execute_script("window.scrollTo({ top: document.body.scrollHeight, behavior: 'instant' })")
      fill_in "start_date", with: date
      wait_for_turbo { click_button "Apply" }
      expect(space_under_the_navbar(".chart-container")).to be_between(0, 40)
    end
  end

  it "stays at the top of a wide page, where a simulation is beside its form" do
    visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")

    expect(page).to have_css(".simulation-outcome")
    expect(scroll_position).to eq(0)
  end

  context "with a guide's link to a simulation, on a phone" do
    before do
      emulate_width(390)
      bitcoin = create(:crypto, symbol: "BTC-USD", name: "Bitcoin")
      seed_asset_values(bitcoin, [Date.new(2020, 5, 11), Date.new(2024, 4, 15)]) { { close: 100.0 } }
      visit article_path("bitcoin-halving")
      wait_for_turbo { click_link "Simulate monthly Bitcoin purchases" }
    end

    after { clear_emulated_width }

    it "stops with the result below the navbar" do
      expect(space_under_the_navbar(".simulation-result")).to be_between(0, 40)
    end

    it "comes back to the place the visitor left, from Turbo's copy of the page or from the server", :aggregate_failures do
      expect(space_under_the_navbar(".simulation-result")).to be_between(0, 40)

      ["", "Turbo.cache.clear()"].each do |script|
        page.execute_script("window.scrollTo({ top: document.body.scrollHeight, behavior: 'instant' })")
        left_at = scroll_position
        wait_for_turbo { within(".footer-nav") { click_link I18n.t("footer.support") } }
        page.execute_script(script)
        wait_for_turbo { page.go_back }

        expect(page).to have_css(".simulation-outcome")
        expect(scroll_position).to be_within(1).of(left_at)
      end
    end

    context "with less motion asked for" do
      include_context "with less motion asked for"

      it "jumps to a new calculation", :aggregate_failures do
        page.execute_script("window.scrollTo({ top: 0, behavior: 'instant' })")
        places = places_on_the_way("document.querySelector('.simulator form').requestSubmit()")

        # The answer may change the page's height on the way. A slide goes through dozens of places.
        expect(places.size).to be < 5
        expect(space_under_the_navbar(".simulation-result")).to be_between(0, 40)
      end
    end

    it "scrolls to a new calculation after coming back" do
      expect(space_under_the_navbar(".simulation-result")).to be_between(0, 40)
      wait_for_turbo { within(".footer-nav") { click_link I18n.t("footer.support") } }
      wait_for_turbo { page.go_back }
      fill_in "amount", with: "250"
      page.execute_script("window.scrollTo({ top: 0, behavior: 'instant' })")
      wait_for_turbo { click_button "Calculate" }

      expect(page).to have_current_path(/amount=250/)
      expect(space_under_the_navbar(".simulation-result")).to be_between(0, 40)
    end
  end
end

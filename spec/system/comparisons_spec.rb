# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Comparing two stocks" do
  include ActiveSupport::Testing::TimeHelpers

  let(:last_session) { Date.current.prev_occurring(:friday) }

  before do
    { "NVDA" => "NVIDIA Corporation", "AMD" => "Advanced Micro Devices" }.each do |symbol, name|
      seed_closes(create(:stock, symbol: symbol, name: name), from: last_session.prev_year(6), to: last_session)
    end
  end

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "picks two stocks and lands on their one address", :aggregate_failures do
      visit comparisons_path
      select "AMD (Advanced Micro Devices)", from: "First"
      select "NVDA (NVIDIA Corporation)", from: "Second"
      click_button "Compare"

      expect(page).to have_current_path("/compare/nvda-vs-amd")
      expect(page).to have_css("h1", text: "NVDA vs AMD")
      expect(page).to have_text("They are not a forecast")
    end
  end

  context "on a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
    end

    after { clear_emulated_width }

    def pick(index, text)
      wrapper = all(".ts-wrapper", minimum: 2)[index]
      wrapper.find(".ts-control").click
      wrapper.find(".option", text: text).click
    end

    it "has the way back from a zoom", :aggregate_failures do
      visit comparison_path("nvda-vs-amd")
      days = read_price_chart("chart.data.labels.length")
      page.scroll_to(find(".chart-body canvas"), align: :center)
      wheel = Selenium::WebDriver::WheelActions::ScrollOrigin.element(find(".chart-body canvas").native)
      page.driver.browser.action.key_down(:control).scroll_from(wheel, 0, -300).key_up(:control).perform

      click_button "Reset zoom"
      eventually(eq(days)) { read_price_chart("chart.scales.x.max - chart.scales.x.min + 1") }
      expect(page).to have_no_button("Reset zoom")
    end

    it "fits the table and chart without sideways scroll", :aggregate_failures do
      emulate_width(360)
      visit comparison_path("nvda-vs-amd")

      expect(page).to have_css("canvas")
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 360
      expect(page.evaluate_script(
        "[...document.querySelectorAll('.article-table-wrap')].every(e => e.scrollWidth <= e.clientWidth)"
      )).to be(true)
    end

    context "with current prices" do
      include_context "with live quotes"

      it "follows both, and fits a 320 px phone in French", :aggregate_failures do
        emulate_width(320)
        visit "/fr/compare/nvda-vs-amd"
        expect(page).to have_text("Depuis la clôture précédente")

        publish(live_quote("NVDA", price: 4_834.72, previous_close: 4_301.5), live_quote("AMD", price: 97.25))

        expect(page).to have_css("td", text: "$4,834.72").and have_css("td .negative", text: "▼ -2.75%")
        expect(page.evaluate_script("document.querySelector('.article-table-wrap').scrollWidth")).to be <= 288
        expect(page.evaluate_script("document.querySelector('td .positive').offsetHeight")).to be < 30
      end

      it "draws the session of both, says it to the keyboard and follows the prices", :aggregate_failures do
        travel_to Time.utc(2026, 12, 23, 17)
        Asset.update_all(current_price_date: Date.new(2026, 12, 22))
        emulate_width(320)
        visit comparison_path("nvda-vs-amd")
        expect(page).to have_css(".pair-chart-room").and have_no_text("Change of each since")
        room = height_of("#pair_chart")

        publish_session(nvda: 102.5, amd: 97.25)
        expect(page).to have_css("h2", text: "Session of Dec 23, 2026")
        expect(find(".pair-chart-names").text.squish).to eq("NVDA +2.50% AMD -2.75%")
        expect(height_of("#pair_chart")).to be_within(1).of(room)
        find(".pair-chart .day-chart-slider", visible: :all).send_keys(:left)
        expect(page).to have_css(".pair-chart .day-chart-reading", text: "11:50 AM · NVDA +1.00% · AMD -1.00%")
        expect(height_of("#pair_chart")).to be_within(1).of(room)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320

        travel(1.second)
        publish_session(nvda: 103.0, amd: 97.25)
        page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
        expect(page).to have_css(".pair-chart-names", text: "+3.00%")
      end

      def height_of(selector) = page.evaluate_script("document.querySelector('#{selector}').offsetHeight")

      def publish_session(prices)
        times = [30, 20, 10].map { |minutes| minutes.minutes.ago.to_i }
        publish(*prices.map do |symbol, price|
          before = price > 100 ? 101.0 : 99.0
          live_quote(symbol.to_s.upcase, price: price, points: times.map { |at| [at, before] }, opens_at: 2.5.hours.ago, closes_at: 4.hours.from_now)
        end)
      end
    end

    it "chooses with the searchable selects" do
      visit comparisons_path
      pick(0, "NVDA (NVIDIA Corporation)")
      pick(1, "AMD (Advanced Micro Devices)")
      click_button "Compare"

      expect(page).to have_current_path("/compare/nvda-vs-amd")
    end
  end
end

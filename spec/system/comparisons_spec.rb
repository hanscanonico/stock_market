# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Comparing two stocks" do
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
      select "AMD — Advanced Micro Devices", from: "First"
      select "NVDA — NVIDIA Corporation", from: "Second"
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
    end

    it "chooses with the searchable selects" do
      visit comparisons_path
      pick(0, "NVDA — NVIDIA Corporation")
      pick(1, "AMD — Advanced Micro Devices")
      click_button "Compare"

      expect(page).to have_current_path("/compare/nvda-vs-amd")
    end
  end
end

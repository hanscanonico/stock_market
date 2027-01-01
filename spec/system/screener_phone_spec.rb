# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Screener on a phone", :js do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.utc(2026, 12, 19, 9))
    dates = Array.new(30) { |i| Date.new(2026, 12, 18) - (29 - i) }
    seed_asset_values(create(:stock, symbol: "AAPL", name: "Apple Inc."), dates) { |_date, i| { close: 100.0 - i } }
    login_as(create(:user), scope: :user)
    accept_cookie_consent
  end

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def right_edge(selector) = page.evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().right")

  it "keeps the form and the matches inside a 320 px screen", :aggregate_failures do
    emulate_width(320)
    visit screeners_path(indicator_kind: "rsi", period: 14, output: "value", comparator: "is_below", threshold: 30)

    expect(page).to have_css(".screener-results", text: "AAPL")
    expect(right_edge(".screener-form-panel")).to be <= 320
    expect(right_edge(".screener-results")).to be <= 320
    expect(right_edge(".screener-results tbody td:last-child")).to be <= 320
  end

  it "leads to what came closest if nothing matches, inside a 320 px screen in French", :aggregate_failures do
    emulate_width(320)
    visit screeners_path(locale: :fr, indicator_kind: "rsi", period: 14, output: "value", comparator: "is_above", threshold: 90)

    expect(page).to have_css(".empty-state", text: "Les plus proches à la dernière clôture, par RSI (14)")
    expect(page_overflow).to eq(0)
    click_link "AAPL 0,00"
    expect(page).to have_current_path("/fr/instruments/AAPL")
  end

  context "with a scan asked from the form" do
    def have_answer_on_top(text)
      satisfy("have #{text} just under the bar") do |page|
        page.has_css?("[role=status]", text: text, visible: :all) &&
          page.document.synchronize(5, errors: [Capybara::ExpectationNotMet]) do
            top = page.evaluate_script("document.querySelector('#screener_results [data-controller=scroll-into-view]').getBoundingClientRect().top")
            bar = page.evaluate_script("document.querySelector('.navbar').getBoundingClientRect().bottom")
            (top - bar).between?(0, 40) || raise(Capybara::ExpectationNotMet, "#{top} under a bar that ends at #{bar}")
          end
      end
    end

    def scan(threshold)
      select "Relative Strength Index (RSI)", from: "indicator_kind"
      select "is below", from: "comparator"
      fill_in "threshold", with: threshold
      click_button "Scan"
    end

    it "brings the matches under the bar, and says how many there are" do
      emulate_width(390)
      visit screeners_path
      scan(30)

      expect(page).to have_answer_on_top("Matches 1")
    end

    it "brings the answer under the bar too if nothing matches" do
      emulate_width(390)
      visit screeners_path
      scan(-1)

      expect(page).to have_answer_on_top("No assets matched the criteria.")
    end

    it "brings the word on an empty watchlist under the bar" do
      emulate_width(390)
      visit screeners_path
      select "My watchlist", from: "category"
      scan(30)

      expect(page).to have_answer_on_top("Your watchlist is empty")
    end

    it "leaves the page in its place for a new order, and moves it for the next scan", :aggregate_failures do
      emulate_width(390)
      visit screeners_path
      scan(30)
      expect(page).to have_answer_on_top("Matches 1")

      page.execute_script("scrollTo({ top: 300, behavior: 'instant' })")
      page.execute_script("document.querySelector('#screener-order-current_price').click()")
      expect(page).to have_css("#screener-order-current_price[aria-current=true]")
      sleep 0.5 # long enough for a smooth scroll to have begun
      expect(page.evaluate_script("scrollY")).to eq(300)

      click_button "Scan"
      expect(page).to have_answer_on_top("Matches 1")
    end
  end
end

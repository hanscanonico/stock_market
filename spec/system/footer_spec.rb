# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Footer" do
  def lists
    all(".footer-nav ul").to_h { |list| [find(id: list["aria-labelledby"]).text, list.all("a, button").map(&:text)] }
  end

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "groups its links under a title that names each list" do
      visit "/support"

      expect(lists).to eq(
        "Markets" => ["Assets", "Market movers", "Best performers", "Most volatile stocks", "Biggest one-day stock moves", "Largest ETFs", "CAC 40 stocks", "Markets this year",
                      "Stock splits"],
        "Index history" => ["Key figures of the indexes", "Returns by holding period", "What $100 a month became", "Which day of the month to invest", "Returns by month", "Returns by quarter", "Sell in May", "Returns by weekday", "Turn of the month", "After a good or a bad year", "January barometer", "January effect", "Super Bowl indicator", "Presidential cycle", "Stocks by president",
                            "French elections", "Fed decision days", "ECB decision days", "Triple witching days", "Clock changes", "Record highs", "Round-number milestones", "Latest sessions in context", "Best and worst days", "Winning and losing streaks", "Days of 1%, 2% or more", "Bear markets", "Corrections", "Worst fall of each year", "Golden and death crosses", "When stocks fall"],
        "Tools" => ["Investment Simulation", "Compare", "Stock alerts", "Market dates", "Strategy backtests", "Claude vs the S&P 500"],
        "VantageLedger" => ["Pricing", "About", "Support", "Privacy", "Cookie settings", "Version française"]
      )
    end

    it "leaves pricing out for a Pro account, in French too", :aggregate_failures do
      login_as(create(:user, :pro), scope: :user)
      visit "/fr/support"

      expect(lists.keys).to eq(["Marchés", "Historique des indices", "Outils", "VantageLedger"])
      expect(lists["VantageLedger"]).not_to include("Tarifs")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "stays inside the page and keeps every link tall enough to tap", :aggregate_failures do
      emulate_width(320)
      visit "/fr/support"
      heights = page.evaluate_script("[...document.querySelectorAll('.footer-nav .footer-link')].map(e => e.offsetHeight)")

      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(heights.min).to be >= 24
    end
  end
end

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
        "Markets" => ["Assets", "Markets today", "Market movers", "Best performers", "Most volatile stocks", "Biggest one-day stock moves", "Largest ETFs", "CAC 40 stocks", "Markets this year",
                      "Stock splits"],
        "Statistics" => ["All statistics", "Key figures of the indexes", "Returns by holding period", "Returns by month", "Fed decision days", "Record highs", "Best and worst days", "Bear markets", "Corrections"],
        "Tools" => ["Investment simulation", "Compare", "Stock alerts", "Market dates", "Strategy backtests", "Classic portfolios",
                    "Claude vs the S&P 500", "AI stock picks", "AI assistants"],
        "VantageLedger" => ["Pricing", "About", "Support", "Privacy", "Cookie settings", "Dark mode", "Pause updates", "Version française"]
      )
    end

    it "leaves pricing out for a Pro account, in French too", :aggregate_failures do
      login_as(create(:user, :pro), scope: :user)
      visit "/fr/support"

      expect(lists.keys).to eq(%w[Marchés Statistiques Outils VantageLedger])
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

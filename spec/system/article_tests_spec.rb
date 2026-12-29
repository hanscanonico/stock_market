# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The test of a strategy in its guide" do
  def store(idea, symbol = "SPY", **) = create(:arena_backtest, :example, example_key: idea, example_symbol: symbol, **)

  def read(guide, locale = :en)
    visit article_path(slug: Article.find(guide).slug(locale), locale: (:fr if locale == :fr))
  end

  def choices(kind) = all(".article-test .is-#{kind} a").map(&:text)

  context "without a browser" do
    before { driven_by(:rack_test) }

    %i[en fr].each do |locale|
      it "is in the guide of every ready-made strategy (#{locale})", :aggregate_failures do
        guides = Arena::RuleTemplate.all.group_by(&:guide)
        guides.values.flatten.each { |template| store(template.key) }

        guides.each do |guide, templates|
          read(guide, locale)
          names = I18n.with_locale(locale) { templates.map(&:name) }

          expect(names).to include(find(".article-test .big-figures dt", match: :first).text)
          expect(choices("idea")).to eq(names.many? ? names : [])
          expect(find(".article-test h2").text).to start_with(names.first) if names.one?
        end
      end
    end

    it "sets the strategy beside simply holding the same asset, and leads to the whole test", :aggregate_failures do
      store("golden_cross", total_return_pct: 4, final_value: 104_000)
      store("golden_cross", "BTC-USD")
      read("golden-cross-death-cross")

      expect(page).to have_css(".article-test h2", text: "Golden cross: would it have worked?", exact_text: true)
      expect(page).to have_css(".article-test .choice-card-answer", text: "No: simply holding the S&P 500 (SPY) did better.")
      expect(choices("asset")).to eq(["S&P 500", "Bitcoin"])

      within(".article-test") { click_link "See the full test" }
      expect(page).to have_css("h1", text: "Golden cross on the S&P 500 (SPY): the strategy, tested")
    end

    it "offers the ideas of the home page in the guide on backtests" do
      %w[dip_in_uptrend golden_cross breakout].each { |idea| store(idea, "AAPL") }
      read("backtest-trading-strategy", :fr)

      expect(find(".article-test h2").text(normalize_ws: true)).to eq("Est-ce que ça aurait marché ?")
      expect(choices("idea")).to eq(["Acheter la baisse", "Croix dorée"])
    end

    it "leaves the guide as it is while the test hasn't run" do
      read("ichimoku-cloud")

      expect(page).to have_css("h2", text: "The classic Ichimoku signals").and have_no_css(".article-test")
    end
  end

  it "changes for another asset without leaving the guide, and says the answer aloud", :aggregate_failures, :js do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    store("breakout", total_return_pct: 4, final_value: 104_000)
    store("breakout", "AAPL")
    create(:stock, symbol: "KO", name: "The Coca-Cola Company")
    create(:arena_stock_result, :charted, example_key: "breakout")
    read("bollinger-bands")
    expect(page).to have_css(".article-test .choice-card-answer", text: "No: simply holding the S&P 500 (SPY) did better.")

    within(".article-test") { click_link "Apple" }
    expect(page).to have_css(".article-test .choice-card-answer", text: "Yes: it did better than simply holding Apple.")
    expect(page).to have_css(".article-test [role=status]", text: "Yes: it did better than simply holding Apple.", visible: :all)
    find_by_id("tested_stock").send_keys("coca")
    find("#tested_stocks [role=option]", text: "The Coca-Cola Company").click
    expect(page).to have_css(".article-test .choice-card-answer", text: "No: simply holding The Coca-Cola Company did better.")
    expect(page).to have_current_path("/articles/bollinger-bands")

    click_link "Breakout: would it have worked?"
    expect(page).to have_current_path(/#tested_idea_title\z/, url: true).and have_css("h2#tested_idea_title")
  end
end

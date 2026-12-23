# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — which strategy picks best" do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:rising) { asset(:stock, "PANW", 50, 55) }
  let(:falling) { asset(:stock, "NET", 50, 45) }

  before do
    stub_const("Arena::StrategyPicks::MIN_MEASURED", 2)
    asset(:etf, "SPY", 100, 101)
    buy("random_monkey", rising, falling)
  end

  def asset(type, symbol, *closes)
    create(type, symbol: symbol).tap do |created|
      closes.each_with_index { |price, day| create(:stock_value, asset: created, date: monday + day, base_price: price) }
    end
  end

  def buy(strategy, *assets)
    agent = create(:arena_agent, strategy_key: strategy, horizon: "week", slug: "#{strategy.dasherize}-week")
    round = create(:arena_round, agent: agent, horizon: "week", started_on: monday, ends_on: monday + 6)
    assets.each { |bought| create(:arena_position, round: round, asset: bought, entry_date: monday) }
  end

  context "with a strategy ahead of the random agent" do
    before { buy("all_weather", rising, asset(:stock, "MSFT", 50, 55)) }

    it "names it under the leaderboard and leads to its agent", :aggregate_failures do
      visit alpha_arena_path

      within("#picks") do
        expect(page).to have_text("So far, All Weather: 100% of its purchases did better than the S&P 500 over the same " \
                                  "days, against 50% for purchases made at random. By that measure, 1 of the 1 " \
                                  "strategies is ahead of the random agent. This covers 4 purchases since Nov 2, 2026")
        expect(all("tbody tr").map(&:text)).to match([/All Weather.*\s2 100% \+9\.00 pts/m,
                                                      /Random Monkey.*\s2 50% -1\.00 pts/m])
        click_link "All Weather"
      end
      expect(page).to have_current_path("/alpha-arena/all-weather-week")
    end

    it "reads naturally in French" do
      visit alpha_arena_path(locale: :fr)

      expect(find_by_id("picks")).to have_text("Selon cette mesure, 1 stratégie sur 1 devance l'agent aléatoire. " \
                                               "Le calcul porte sur 4 achats depuis le 2 novembre 2026")
    end
  end

  context "with every strategy behind it" do
    before { buy("all_weather", falling, asset(:stock, "MSFT", 50, 45)) }

    it "says that none does better than picking at random" do
      visit alpha_arena_path

      expect(find_by_id("picks")).to have_text("So far, none does better than picking at random: 50% of the random")
        .and have_no_text("ahead of the random agent")
    end
  end

  it "shows nothing while the random agent has no rival" do
    visit alpha_arena_path

    expect(page).to have_no_css("#picks")
  end
end

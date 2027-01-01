# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What Claude sells and what it keeps" do
  def bars = all("#winners-and-losers-bars > li").map { |row| row.text.squish }

  before do
    stub_const("Arena::WinnersAndLosers::ENOUGH_POSITIONS", 3)
    sale_day(create(:arena_agent, strategy_key: "claude_haiku"), { "H1" => 110, "H2" => 90, "H3" => 95 },
             sold: %w[H2], model: "claude-haiku-5-5")
    sale_day(create(:arena_agent, strategy_key: "claude_opus"), { "O1" => 110, "O2" => 90 }, sold: %w[O2])
    sale_day(create(:arena_agent, strategy_key: "claude_opus", horizon: "two_weeks"), { "O1" => 110, "O2" => 90 },
             sold: %w[O1])
    sale_day(create(:arena_agent, strategy_key: "claude_opus", horizon: "three_weeks"), { "O1" => 110, "O2" => 90 },
             sold: %w[O2], model: "claude-opus-5-6")
    sale_day(create(:arena_agent, strategy_key: "bollinger_breakout"), { "B1" => 110, "B2" => 90 }, sold: %w[B1])
    sale_day(create(:arena_agent, strategy_key: "dog_of_week"), { "D1" => 110, "D2" => 90, "D3" => 80 }, sold: %w[D1])
  end

  it "sets what the models sold on the days with a sale beside people and two rules", :aggregate_failures do
    visit "/alpha-arena/claude"

    within("#winners-and-losers") do
      expect(find_by_id("winners-and-losers-found").text).to eq(
        "On the days Claude sold something, it sold 50% of its losing positions and 33% of its winning ones: the reverse."
      )
      expect(bars).to eq([
        "People, 1987 to 1993 10,000 accounts at a US discount broker Winning positions sold 15% (13,883 of 93,541) Losing positions sold 10% (11,930 of 122,278)",
        "Claude, together Claude Haiku 5.5 and Claude Opus 5.5 Winning positions sold 33% (1 of 3) Losing positions sold 50% (2 of 4)",
        "Claude Haiku 5.5 Winning positions sold 0% (0 of 1) Losing positions sold 50% (1 of 2)",
        "Claude Opus 5.5 Winning positions sold 50% (1 of 2) Losing positions sold 50% (1 of 2)",
        "Claude Opus 5.6 Too few positions yet: 2 of the 3 it takes.",
        "Breakout Hunter Just closed above its usual range Too few positions yet: 2 of the 3 it takes.",
        "Dog Catcher Fell the most over the last five sessions Winning positions sold 100% (1 of 1) Losing positions sold 0% (0 of 2)"
      ])
      expect(page).to have_text("They traded real money and paid tax on their gains.")
      expect(page).to have_text("choose from a list of names that favours what has been rising")
      expect(find_by_id("winners-and-losers-paid").text)
        .to eq("Too early to say: no day with a sale is four weeks old yet.")

      find("summary", text: "How it is counted").click
      expect(page).to have_text("One kept is a gain if the day's high and low were both above the price paid")
      expect(all("#winners-and-losers-bands tbody tr").map { |row| row.text.squish })
        .to eq(["Loss of 10% or more 67% (2 of 3)", "Loss of 5% to 10% 0% (0 of 1)", "Gain of 5% to 10% 33% (1 of 3)"])
    end
  end

  it "speaks French" do
    visit "/fr/alpha-arena/claude"

    within("#winners-and-losers") do
      expect(find_by_id("winners-and-losers-found").text).to eq(
        "Les jours où Claude a vendu quelque chose, il a vendu 50 % de ses positions perdantes et 33 % de ses " \
        "gagnantes : l'inverse."
      )
      expect(bars.second).to eq("Claude, tous modèles Claude Haiku 5.5 et Claude Opus 5.5 Positions gagnantes " \
                                "vendues 33 % (1 sur 3) Positions perdantes vendues 50 % (2 sur 4)")
      expect(page).to have_css("h3", text: "Est-ce que ça a payé ?")
    end
  end
end

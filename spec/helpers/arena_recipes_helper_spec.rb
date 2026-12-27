# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaRecipesHelper do
  def mix(percents, rebalance = "year")
    Arena::Mix.build("mix" => percents.map { |symbol, percent| { "symbol" => symbol, "percent" => percent } }, "rebalance" => rebalance)
  end

  def sentences(...) = helper.arena_recipe_sentences(mix(...))

  it "says what a mix holds, what it keeps in cash and how often it goes back to its percentages", :aggregate_failures do
    expect(sentences({ "SPY" => 60, "IEF" => 32.5 })).to eq(["Holds 60% SPY and 32.5% IEF", "Keeps the other 7.5% in cash", "Rebalances on the first trading day of each year"])
    expect(sentences({ "SPY" => 60, "IEF" => 40 }, "never")).to eq(["Holds 60% SPY and 40% IEF", "Never rebalances: the percentages move with the prices"])
    expect(sentences({ "SPY" => 100 })).to eq(["Holds 100% SPY"])
    expect(helper.arena_recipe_summary(mix({ "SPY" => 60, "IEF" => 30 }))).to eq("Holds 60% SPY and 30% IEF")
  end

  it "says it in French" do
    french = I18n.with_locale(:fr) { sentences({ "SPY" => 60, "IEF" => 32.5 }, "quarter") }

    expect(french.map { |sentence| sentence.tr("\u00a0", " ") }).to eq(["Détient SPY (60 %) et IEF (32,5 %)", "Garde les 7,5 % restants en liquidités", "Rééquilibre le premier jour de bourse de chaque trimestre"])
  end

  it "says what a user's rules do" do
    rulebook = build(:arena_backtest, :own_rules).recipe

    expect(helper.arena_recipe_sentences(rulebook)).to eq(helper.arena_rulebook_sentences(rulebook))
    expect(helper.arena_recipe_summary(rulebook)).to start_with("Stocks. Buys when")
  end
end

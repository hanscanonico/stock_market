# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaRecipesHelper do
  def mix(percents, rebalance = "year") = Arena::Mix.build(mix_config(rebalance, percents))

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

  describe "a rotation" do
    def rotation(**) = Arena::Rotation.build({ symbols: %w[SPY VEU GLD], top_n: 2, months: 6, ** })
    def sentences(...) = helper.arena_recipe_sentences(rotation(...)).map { |sentence| sentence.tr("\u00a0", " ") }

    it "says what it chooses, what it holds in place of what fell, and how often", :aggregate_failures do
      expect(sentences(refuge: "cash")).to eq(["Holds in equal parts the 2 assets that rose the most over the last 6 months, among GLD, SPY, and VEU",
                                               "Holds cash in place of any that fell", "Chooses again every month, counted from the day it starts"])
      expect(sentences(top_n: 1, months: 1, refuge: "BND", rebalance: "week"))
        .to eq(["Holds the asset that rose the most over the last month, among GLD, SPY, and VEU",
                "Holds BND instead if it fell", "Chooses again every week, counted from the day it starts"])
      expect(sentences(rebalance: "quarter").drop(1)).to eq(["Holds them even if they fell", "Chooses again every three months, counted from the day it starts"])
      expect(helper.arena_recipe_summary(rotation)).to eq("Holds in equal parts the 2 assets that rose the most over the last 6 months, among GLD, SPY, and VEU")
    end

    it "names no number of assets that would be all of them", :aggregate_failures do
      expect(sentences(top_n: 3, refuge: "BND").first(2)).to eq(["Holds each of these that rose over the last 6 months, in equal parts: GLD, SPY, and VEU",
                                                                 "Holds BND in place of any that fell"])
      expect(sentences(symbols: %w[SPY], top_n: 1, months: 12, refuge: "BND", rebalance: "year"))
        .to eq(["Holds SPY if it rose over the last 12 months, and BND if it fell", "Chooses again every year, counted from the day it starts"])
      expect(sentences(symbols: %w[SPY], top_n: 1, refuge: "cash").first).to eq("Holds SPY if it rose over the last 6 months, and cash if it fell")
    end

    it "says it in French", :aggregate_failures do
      I18n.with_locale(:fr) do
        expect(sentences(refuge: "BND")).to eq(["Détient à parts égales les 2 actifs qui ont le plus monté au cours des 6 derniers mois, parmi GLD, SPY et VEU",
                                                "Détient BND à la place de ceux qui ont baissé", "Choisit de nouveau chaque mois, à compter du premier jour"])
        expect(sentences(top_n: 1, months: 1).first(2)).to eq(["Détient l'actif qui a le plus monté au cours du dernier mois, parmi GLD, SPY et VEU", "Le détient même s'il a baissé"])
        expect(sentences(top_n: 3, refuge: "cash").first).to eq("Détient à parts égales ceux de ces actifs qui ont monté au cours des 6 derniers mois : GLD, SPY et VEU")
        expect(sentences(symbols: %w[SPY], top_n: 1, refuge: "cash").first).to eq("Détient SPY s'il a monté au cours des 6 derniers mois, et des liquidités s'il a baissé")
      end
    end
  end

  it "says that a schedule starts over with each round of a fixed length", :aggregate_failures do
    rotation = Arena::Rotation.build(symbols: %w[SPY], top_n: 1, months: 6, refuge: "cash", rebalance: "year")

    expect(helper.arena_recipe_sentences(rotation, in_rounds: true).last(2)).to eq(["Chooses again every year, counted from the day it starts", "Starts over with each round"])
    expect(helper.arena_recipe_sentences(mix({ "SPY" => 100 }), in_rounds: true)).to eq(["Holds 100% SPY", "Starts over with each round"])
  end

  it "offers the schedules from the shortest", :aggregate_failures do
    expect(helper.arena_schedule_options(Arena::Rotation)).to eq([["Every week", "week"], ["Every month", "month"], ["Every three months", "quarter"], ["Every year", "year"]])
    expect(helper.arena_schedule_options(Arena::Mix).map(&:last)).to eq(%w[year quarter month never])
  end

  it "says what a user's rules do" do
    rulebook = build(:arena_backtest, :own_rules).recipe

    expect(helper.arena_recipe_sentences(rulebook, in_rounds: true)).to eq(helper.arena_rulebook_sentences(rulebook))
    expect(helper.arena_recipe_summary(rulebook)).to start_with("Stocks. Buys when")
  end
end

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

  it "names an asset as people call it", :aggregate_failures do
    expect(sentences({ "SPY" => 60, "GC=F" => 40 }).first).to eq("Holds 60% SPY and 40% Gold")
    expect(I18n.with_locale(:fr) { sentences({ "SPY" => 60, "GC=F" => 40 }).first }.tr("\u00a0", " ")).to eq("Détient SPY (60 %) et Or (40 %)")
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
      expect(sentences(symbols: %w[BTC-USD], top_n: 1, refuge: "GC=F").first).to eq("Holds Bitcoin if it rose over the last 6 months, and Gold if it fell")
      expect(sentences(symbols: %w[SPY BTC-USD], top_n: 1, refuge: "GC=F").second).to eq("Holds Gold instead if it fell")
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

  describe "a user's rules" do
    let(:oversold) { { "indicator_kind" => "rsi", "period" => 14, "comparator" => "is_below", "threshold" => 30 } }
    let(:cheap) { { "indicator_kind" => "price", "comparator" => "is_below", "compare_kind" => "sma", "compare_period" => 200 } }

    def sentences(buy: [oversold], **) = helper.arena_rulebook_sentences(Arena::Rulebook.build({ buy: buy, ** }.deep_stringify_keys))
    def orders_of(key) = helper.arena_rulebook_sentences(Arena::RuleTemplate.find(key).rulebook)[1, 2]

    it "say what they trade, what makes them buy and sell, and what they take first", :aggregate_failures do
      rulebook = build(:arena_backtest, :own_rules).recipe

      expect(helper.arena_recipe_sentences(rulebook, in_rounds: true)).to eq(helper.arena_rulebook_sentences(rulebook))
      expect(helper.arena_recipe_label(rulebook)).to eq("Stocks. Buys when its 14-day RSI is below 30")
      expect(sentences).to eq(["Can trade: Everything (stocks, ETFs, indices, crypto, commodities)", "Buys when its 14-day RSI is below 30",
                               "Sells when that stops being true", "If more match than it can hold, takes those that did best over the past month"])
      expect(sentences(symbols: %w[KO]).last).to eq("Sells when that stops being true")
      expect(sentences(symbols: %w[KO MC.PA BTC-USD]).first).to eq("Can trade: Bitcoin, KO, and LVMH")
    end

    it "sum up in one line what buys, what sells, the limits and a ranking other than the default", :aggregate_failures do
      summary = ->(**rules) { helper.arena_recipe_summary(Arena::Rulebook.build({ symbols: %w[KO], buy: [oversold], **rules }.deep_stringify_keys)) }

      expect(summary.call).to eq("KO. Buys when its 14-day RSI is below 30. Sells when that stops being true")
      expect(summary.call(sell: [oversold.merge("comparator" => "is_above", "threshold" => 70)], stop_loss: 10))
        .to eq("KO. Buys when its 14-day RSI is below 30. Sells when its 14-day RSI is above 70. Sells at the first close 10% or more below the price paid")
      expect(summary.call(symbols: %w[KO SPY])).to end_with("Sells when that stops being true")
      expect(summary.call(symbols: %w[KO SPY], rank_by: "weakest")).to end_with("takes those that did worst over the past month")
    end

    it "say at what loss and gain they sell, next to the default exit or in place of it", :aggregate_failures do
      default = "Sells when that stops being true"
      expect(sentences).to include(default).and have_attributes(size: 4)
      expect(sentences(stop_loss: 7.5)).to include(default, "Sells at the first close 7.5% or more below the price paid")
      expect(sentences(take_profit: 1000)).to include("Sells at the first close 1,000% or more above the price paid")
      expect(sentences(take_profit: 20)).not_to include(default)
      expect(sentences(stop_loss: 10, take_profit: 20))
        .to include("Sells at the first close at least 10% below or 20% above the price paid")
    end

    it "say apart that a trailing stop follows the peak" do
      expect(sentences(stop_loss: 10, trailing_stop: 12.5).last(3).first(2))
        .to eq(["Sells at the first close 10% or more below the price paid",
                "Sells at the first close 12.5% or more below its peak, the highest close since it was bought"])
    end

    it "join several conditions, any of which ends the holding", :aggregate_failures do
      expect(sentences(buy: [oversold, cheap])[1, 2]).to eq(["Buys when its 14-day RSI is below 30 and the price is below its 200-day average",
                                                             "Sells when one of these stops being true"])
      expect(sentences(sell: [oversold, cheap])[2]).to eq("Sells when its 14-day RSI is below 30 or the price is below its 200-day average")
      I18n.with_locale(:fr) do
        expect(sentences(buy: [oversold, cheap])[1, 2])
          .to eq(["Achète quand son RSI à 14 jours est en dessous de 30 et que le prix est en dessous de sa moyenne à 200 jours",
                  "Vend quand l'une de ces conditions n'est plus vraie"])
      end
    end

    it "name in everyday words what the well-known strategies read", :aggregate_failures do
      expect(orders_of("golden_cross")).to eq(["Buys when its 50-day average is above its 200-day average", "Sells when that stops being true"])
      expect(orders_of("breakout")).to eq(["Buys when the price is above its upper Bollinger band (20 days)", "Sells when the price is below its 20-day average"])
      expect(orders_of("macd_crossover")).to eq(["Buys when its MACD crosses above its signal line", "Sells when its MACD is below its signal line"])
      expect(orders_of("ema_9_21").first).to eq("Buys when its 9-day average (EMA) is above its 21-day average (EMA)")
      I18n.with_locale(:fr) do
        expect(orders_of("golden_cross")).to eq(["Achète quand sa moyenne à 50 jours est au-dessus de sa moyenne à 200 jours", "Vend quand ce n'est plus vrai"])
      end
    end

    it "keep the usual name of the other indicators", :aggregate_failures do
      strong = { "indicator_kind" => "adx", "output" => "adx", "period" => 14, "comparator" => "is_above", "threshold" => 25 }

      expect(sentences(buy: [strong])[1]).to eq("Buys when ADX (14) is above 25")
      expect(I18n.with_locale(:fr) { sentences(buy: [strong])[1] }).to eq("Achète quand ADX (14) est au-dessus de 25")
    end

    it "call a channel by the days before, unless something else than the price is compared with it", :aggregate_failures do
      channel = { "compare_kind" => "donchian_channels", "compare_period" => 20, "compare_output" => "upper" }
      breakout = { "indicator_kind" => "price", "comparator" => "is_above", **channel }

      expect(sentences(buy: [breakout])[1]).to eq("Buys when the price is above its highest price of the 20 days before")
      expect(I18n.with_locale(:fr) { sentences(buy: [breakout])[1] }).to eq("Achète quand le prix est au-dessus de son plus haut des 20 jours précédents")

      average = breakout.merge("indicator_kind" => "sma", "period" => 50)
      expect(sentences(buy: [average])[1]).to eq("Buys when its 50-day average is above its highest price of the last 20 days")
      expect(I18n.with_locale(:fr) { sentences(buy: [average.merge("compare_output" => "middle")])[1] })
        .to eq("Achète quand sa moyenne à 50 jours est au-dessus de son milieu de fourchette des 20 derniers jours")
    end

    it "say the same of an alert on one of them", :aggregate_failures do
      params = { "asset_id" => 1, "indicator_kind" => "sma", "period" => 200, "output" => "value", "comparator" => "crosses_below", "compare_kind" => "price" }

      expect(helper.arena_alert_condition(params)).to eq("The price crosses above its 200-day average")
      expect(I18n.with_locale(:fr) { helper.arena_alert_condition(params) }).to eq("Le prix passe au-dessus de sa moyenne à 200 jours")
    end

    it "name the instrument that a rule watches, in its own unit", :aggregate_failures do
      fear = { indicator_kind: "price", comparator: "is_above", threshold: 30, watch: "^VIX" }
      trend = { indicator_kind: "price", comparator: "is_above", compare_kind: "sma", compare_period: 200,
                compare_output: "value", watch: "QQQ" }
      calm = { indicator_kind: "rsi", period: 14, comparator: "is_below", threshold: 30, watch: "^VIX" }
      french = ->(buy) { I18n.with_locale(:fr) { sentences(buy: buy)[1] }.tr("\u00a0", " ") }

      expect(sentences(buy: [fear])[1]).to eq("Buys when the VIX is above 30")
      expect(french.call([fear])).to eq("Achète quand le VIX est au-dessus de 30")
      expect(sentences(buy: [trend])[1]).to eq("Buys when the Nasdaq-100 (QQQ) is above its 200-day average")
      expect(french.call([trend])).to eq("Achète quand le Nasdaq-100 (QQQ) est au-dessus de sa moyenne à 200 jours")
      expect(sentences(buy: [calm])[1]).to eq("Buys when the VIX has its 14-day RSI below 30")
      expect(french.call([calm])).to eq("Achète quand le VIX a son RSI à 14 jours en dessous de 30")
      expect(sentences(buy: [fear.merge(watch: "MC.PA", threshold: 600)])[1]).to eq("Buys when LVMH is above €600")
    end

    it "write a rate, a pair and a fund without a usual name as a sentence, in both languages", :aggregate_failures do
      level = ->(symbol, number) { [{ indicator_kind: "price", comparator: "is_above", threshold: number, watch: symbol }] }
      french = ->(buy) { I18n.with_locale(:fr) { sentences(buy: buy)[1] }.tr("\u00a0", " ") }

      expect(sentences(buy: level.call("^TNX", 4.5))[1]).to eq("Buys when the US 10 Year Treasury yield is above 4.5%")
      expect(french.call(level.call("^TNX", 4.5))).to eq("Achète quand le taux américain à 10 ans est au-dessus de 4,5 %")
      expect(sentences(buy: level.call("EURUSD=X", 1.1))[1]).to eq("Buys when the EUR/USD rate is above 1.1")
      expect(french.call(level.call("EURUSD=X", 1.1))).to eq("Achète quand le cours EUR/USD est au-dessus de 1,1")
      expect(sentences(buy: level.call("EQQQ.L", 900))[1]).to eq("Buys when EQQQ.L is above £900")
      expect(french.call(level.call("EQQQ.L", 900))).to eq("Achète quand EQQQ.L est au-dessus de 900 £")
    end

    it "name the instrument that an alert on a watched rule waits for", :aggregate_failures do
      params = { "asset_id" => 1, "indicator_kind" => "price", "comparator" => "crosses_above", "threshold" => 30.0, "watch" => "^VIX" }

      expect(helper.arena_alert_condition(params)).to eq("The VIX crosses above 30")
      expect(I18n.with_locale(:fr) { helper.arena_alert_condition(params) }).to eq("Le VIX passe au-dessus de 30")
    end

    it "have a word for every line that a ready-made strategy reads, in both languages" do
      rules = Arena::RuleTemplate.all.map(&:rulebook).flat_map { |rulebook| rulebook.buy + rulebook.sell }
      specs = rules.map { Indicators::IndicatorSpec.left(it) } + rules.select { it.threshold.blank? }.map { Indicators::IndicatorSpec.compare(it) }
      keys = specs.map { |spec| "arena.rulebook.series.#{spec.kind}.#{spec.output.presence || 'value'}" }.uniq

      expect(%i[en fr].product(keys).reject { |locale, key| I18n.exists?(key, locale) }).to be_empty
    end
  end
end

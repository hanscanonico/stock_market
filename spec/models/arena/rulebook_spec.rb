# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Rulebook do
  let(:oversold) { { "indicator_kind" => "rsi", "period" => "14", "comparator" => "is_below", "threshold" => "35" } }
  let(:recovered) { oversold.merge("comparator" => "is_above", "threshold" => "55") }
  let(:blank_row) { { "indicator_kind" => "", "comparator" => "is_above", "threshold" => "" } }

  def errors_for(fields)
    described_class.build(fields).tap(&:validate).errors.full_messages
  end

  it "reads a submitted form, dropping the rows left empty" do
    book = described_class.build("category" => "stock", "rank_by" => "weakest",
                                 "buy" => { "0" => oversold, "1" => blank_row }, "sell" => { "0" => recovered })

    expect(book).to be_valid
    expect(book.to_config).to eq(
      "category" => "stock", "rank_by" => "weakest",
      "buy" => [{ "indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "is_below",
                  "threshold" => 35.0 }],
      "sell" => [{ "indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "is_above",
                   "threshold" => 55.0 }]
    )
  end

  it "needs a buy rule" do
    expect(errors_for("sell" => [recovered])).to eq(["Add at least one buy rule."])
  end

  context "with a stop-loss and a profit target" do
    let(:book) { described_class.build("buy" => [oversold], "stop_loss" => "10", "take_profit" => "25.5") }

    it "keeps them as numbers, and leaves them out of a book without any" do
      expect(book.to_config).to include("stop_loss" => 10.0, "take_profit" => 25.5)
      expect(described_class.build("buy" => [oversold], "stop_loss" => "").to_config.keys).to eq(%w[rank_by buy sell])
    end

    it "is reached at a close that far from the price paid, on either side", :aggregate_failures do
      { 89.99 => true, 90 => true, 90.01 => false, 125.49 => false, 125.5 => true }.each do |close, reached|
        expect(book.limit_reached?(paid: 100.to_d, close: close.to_d, peak: 200.to_d)).to be(reached), "at #{close}"
      end
    end

    it "refuses what no holding could reach, or what isn't a number" do
      expect(errors_for("buy" => [oversold], "stop_loss" => "100", "take_profit" => "ten"))
        .to eq(["The stop-loss must be a number between 1 and 90.",
                "The profit target must be a number between 1 and 1,000."])
    end

    it "takes the ends of each range and nothing past them, a comma for the decimal mark, and no infinity" do
      { "stop_loss" => %w[1 90 7,5], "take_profit" => %w[1 1000] }.each do |limit, values|
        values.each { |value| expect(errors_for("buy" => [oversold], limit => value)).to be_empty, "#{limit} #{value}" }
      end
      { "stop_loss" => %w[0.99 90.01 -5 1e400 NaN], "take_profit" => %w[0.99 1000.5 -1e400] }.each do |limit, values|
        values.each { |value| expect(errors_for("buy" => [oversold], limit => value).size).to eq(1), "#{limit} #{value}" }
      end
    end

    it "lets a crossing buy without a sell rule, given a target to sell at" do
      crossing = oversold.merge("comparator" => "crosses_below")

      expect(errors_for("buy" => [crossing], "take_profit" => "10")).to be_empty
      expect(errors_for("buy" => [crossing], "stop_loss" => "10")).to include(/a crossing lasts only one day/)
    end

    it "takes a trailing stop as a way out for a crossing, measured from the peak alone", :aggregate_failures do
      trailing = described_class.build("buy" => [oversold.merge("comparator" => "crosses_below")], "trailing_stop" => "10")

      expect(trailing).to be_valid
      expect(trailing.to_config).to include("trailing_stop" => 10.0)
      { 180 => true, 180.01 => false }.each do |close, reached|
        expect(trailing.limit_reached?(paid: 100.to_d, close: close.to_d, peak: 200.to_d)).to be(reached), "at #{close}"
      end
      expect(errors_for("buy" => [oversold], "trailing_stop" => "91"))
        .to eq(["The trailing stop must be a number between 1 and 90."])
    end

    it "has no exit alert with only a target to sell at, as a limit depends on the price paid" do
      expect(book.alerts.keys).to eq([:buy])
      expect(described_class.build("buy" => [oversold], "stop_loss" => "10").alerts.keys).to eq(%i[buy sell])
    end
  end

  context "with chosen assets" do
    before { %w[MSFT NVDA].each { |symbol| create(:stock, symbol: symbol, asset_values_count: 2) } }

    it "trades them instead of a category, each once" do
      book = described_class.build("category" => "crypto", "symbols" => ["NVDA", "", "MSFT", "NVDA"], "buy" => [oversold])

      expect(book).to be_valid
      expect(book.to_config).to include("symbols" => %w[MSFT NVDA])
      expect(book.to_config).not_to include("category")
    end

    it "asks for one once the form says that they are to be chosen", :aggregate_failures do
      expect(errors_for("category" => "chosen", "buy" => [oversold])).to eq(["Choose at least one asset, or a whole list."])
      expect(errors_for("category" => "chosen", "symbols" => ["MSFT"], "buy" => [oversold])).to be_empty
    end

    it "follows a symbol to its successor" do
      stub_const("SymbolsNames::Successors::SYMBOLS", { "OLD" => "NVDA" })

      expect(described_class.build("symbols" => ["OLD"], "buy" => [oversold]).symbols).to eq(["NVDA"])
    end

    it "refuses what the Arena can't trade" do
      create(:foreign_exchange, symbol: "EURUSD=X", asset_values_count: 2)

      expect(errors_for("symbols" => %w[MSFT NOPE EURUSD=X], "buy" => [oversold]))
        .to eq(["A strategy can't trade EURUSD=X and NOPE."])
    end

    it "takes ten at most" do
      expect(errors_for("symbols" => ("A".."K").to_a, "buy" => [oversold])).to eq(["Choose at most 10 assets."])
    end
  end

  it "leaves a single asset no number of holdings to choose", :aggregate_failures do
    expect(described_class.build("symbols" => %w[KO], "buy" => [oversold]).own_numbers).to eq(%w[top_n])
    expect(described_class.build("symbols" => %w[KO PEP], "buy" => [oversold]).own_numbers).to be_empty
    expect(described_class.build("category" => "stock", "buy" => [oversold]).own_numbers).to be_empty
  end

  context "with a rule that watches another instrument" do
    let(:fear) { { "indicator_kind" => "price", "comparator" => "is_above", "threshold" => "30", "watch" => "^VIX" } }
    let(:calm) { fear.merge("comparator" => "is_below", "threshold" => "20") }

    before do
      vix = create(:asset, symbol: "^VIX", currency: "USD", assetable: build(:assets_index))
      seed_asset_values(vix, [Date.new(2026, 12, 29), Date.new(2026, 12, 30)]) { |_date, i| { close: [9.5, 82.7][i] } }
      vix.update_columns(asset_values_count: 2)
      create(:etf, symbol: "SPY", asset_values_count: 2)
    end

    it "sets its price against a plain number, and keeps the instrument in its config" do
      book = described_class.build("symbols" => ["SPY"], "buy" => [fear], "sell" => [calm])

      expect(book.tap(&:validate).errors.full_messages).to be_empty
      expect(book.to_config["buy"]).to eq([{ "indicator_kind" => "price", "comparator" => "is_above",
                                             "threshold" => 30.0, "watch" => "^VIX" }])
      expect(book.watched_symbols).to eq(["^VIX"])
    end

    it "still refuses a plain number for the price of the assets it trades" do
      expect(errors_for("symbols" => ["SPY"], "buy" => [fear.except("watch")]).first)
        .to include("one number can't fit every asset")
    end

    it "refuses a number in another unit than the instrument's prices" do
      expect(errors_for("symbols" => ["SPY"], "buy" => [fear.merge("threshold" => "3000")]))
        .to eq(["Since its first price, the VIX has closed between 9.5 and 82.7, so 3,000 must be in another unit. " \
                "Write the number as its price is shown: in points for an index, in its currency for a share."])
      expect(errors_for("symbols" => ["SPY"], "buy" => [fear.merge("threshold" => "0.9")])).to be_present
      expect(errors_for("symbols" => ["SPY"], "buy" => [fear.merge("threshold" => "827")])).to be_empty
    end

    it "refuses a rate written as a fraction of one" do
      rate = create(:asset, symbol: "^IRX", name: "US 3 Month Treasury", currency: "USD", assetable: build(:assets_interest_rate),
                            asset_values_count: 2)
      seed_asset_values(rate, [Date.new(2021, 6, 1), Date.new(2026, 12, 30)]) { |_date, i| { close: [0.01, 5.3][i] } }
      level = ->(threshold) { [fear.merge("watch" => "^IRX", "threshold" => threshold)] }

      expect(errors_for("symbols" => ["SPY"], "buy" => level.call("0.05")))
        .to eq(["US 3 Month Treasury is in percent, so 0.05 means 0.05%. For 5%, write 5."])
      expect(errors_for("symbols" => ["SPY"], "buy" => level.call("0.5"))).to be_empty
      expect(errors_for("symbols" => ["SPY"], "buy" => level.call("4.5"))).to be_empty
    end

    it "refuses an instrument without prices" do
      expect(errors_for("symbols" => ["SPY"], "buy" => [fear.merge("watch" => "NOPE")]))
        .to eq(["There are no prices to read for NOPE: choose another instrument."])
    end

    it "refuses a crossing, which two markets' days can't agree on" do
      expect(errors_for("symbols" => ["SPY"], "buy" => [fear.merge("comparator" => "crosses_above")]).first)
        .to include("can only be “is above” or “is below” on another instrument")
    end

    it "offers alerts that carry the instrument they watch, but none on a price level, a price alert's" do
      rsi = { "indicator_kind" => "rsi", "period" => "14", "output" => "value", "watch" => "^VIX" }
      book = described_class.build("symbols" => ["SPY"], "buy" => [rsi.merge("comparator" => "is_above", "threshold" => "70")],
                                   "sell" => [rsi.merge("comparator" => "is_below", "threshold" => "50")])

      expect(book.alerts.transform_values { |alert| alert.values_at("comparator", "watch") })
        .to eq(buy: %w[crosses_above ^VIX], sell: %w[crosses_below ^VIX])
      expect(described_class.build("symbols" => ["SPY"], "buy" => [fear], "sell" => [calm]).alerts).to eq({})
    end

    it "never counts two rules on different instruments as exclusive" do
      own = { "indicator_kind" => "price", "comparator" => "is_below", "compare_kind" => "sma",
              "compare_period" => "200", "compare_output" => "value" }
      watched = own.merge("comparator" => "is_above", "watch" => "QQQ")
      rules = [own, watched].map { |fields| Arena::Rule.build(fields) }

      expect(rules.first.excludes?(rules.last)).to be(false)
      expect(rules.last.excludes?(Arena::Rule.build(own.merge("watch" => "QQQ")))).to be(true)
    end
  end

  describe "#alerts" do
    let(:overbought) { oversold.merge("comparator" => "is_above", "threshold" => 70) }

    def alerts_of(fields) = described_class.build(fields).alerts.transform_values { |alert| alert.values_at("comparator", "threshold") }

    it "follows its one buy rule and its exit", :aggregate_failures do
      expect(alerts_of("buy" => [oversold], "sell" => [overbought]))
        .to eq(buy: ["crosses_below", 35.0], sell: ["crosses_above", 70.0])
      expect(alerts_of("buy" => [oversold])).to eq(buy: ["crosses_below", 35.0], sell: ["crosses_above", 35.0])
    end

    it "has none for an exit that can hold along with the entry" do
      uptrend = { "indicator_kind" => "price", "comparator" => "is_above", "compare_kind" => "sma", "compare_period" => 200,
                  "compare_output" => "value" }

      expect(described_class.build("buy" => [uptrend], "sell" => [overbought]).alerts).to be_empty
    end

    it "leaves out what one condition can't tell", :aggregate_failures do
      expect(alerts_of("buy" => [oversold, overbought])).to be_empty
      expect(alerts_of("buy" => [oversold], "sell" => [overbought, recovered]).keys).to eq([:buy])
    end
  end

  it "names the rule that is wrong" do
    expect(errors_for("buy" => [oversold, oversold.merge("period" => "112")]))
      .to eq(["Buy rule 2: period must be a whole number between 2 and 111 for this indicator."])
  end

  it "takes any number of days on either side of a comparison, up to what each indicator needs to settle", :aggregate_failures do
    cross = { "indicator_kind" => "ema", "period" => 9, "output" => "value", "comparator" => "crosses_above",
              "compare_kind" => "ema", "compare_period" => 21, "compare_output" => "value" }

    expect(errors_for("buy" => [cross], "sell" => [oversold.merge("period" => 2)])).to be_empty
    expect(errors_for("buy" => [cross.merge("period" => 1, "compare_period" => 251)], "take_profit" => 10))
      .to eq(["Buy rule 1: period must be a whole number between 2 and 250 for this indicator and " \
              "comparison period must be a whole number between 2 and 250 for this indicator."])
  end

  it "joins what a rule lacks into one sentence, in English and in French", :aggregate_failures do
    unfinished = { "buy" => [{ "indicator_kind" => "rsi", "period" => "14" }] }

    expect(errors_for(unfinished)).to eq(["Buy rule 1: condition can't be blank and the comparison needs a number or an indicator."])
    expect(I18n.with_locale(:fr) { errors_for(unfinished) })
      .to eq(["Règle d'achat 1\u00a0: condition doit être remplie et la comparaison demande un nombre ou un indicateur."])
  end

  it "asks for an indicator to compare the price with, not a number" do
    price = { "indicator_kind" => "price", "comparator" => "is_above", "threshold" => "100" }

    expect(errors_for("buy" => [price])).to contain_exactly(/\ABuy rule 1: compare the price with an indicator/)
    expect(errors_for("buy" => [price.merge("compare_kind" => "price")])).to contain_exactly(/compare the price with/)
  end

  it "refuses a threshold that isn't a finite number, still saying so once it was saved" do
    %w[NaN Infinity 1e400 abc].each do |typed|
      config = described_class.build("buy" => [oversold.merge("threshold" => typed)]).to_config

      expect(errors_for(config.as_json)).to eq(["Buy rule 1: value must be a number, written with a point for decimals (for example 1.5)."])
    end
  end

  it "ignores a side that isn't a list of rules" do
    expect(errors_for("buy" => oversold)).to eq(["Add at least one buy rule."])
    expect(errors_for("buy" => [oversold], "sell" => "rsi")).to be_empty
  end

  it "wants a sell rule beside a crossing, which holds for one day only" do
    crossing = oversold.merge("comparator" => "crosses_above")

    expect(errors_for("buy" => [crossing])).to contain_exactly(/Add a sell rule/)
    expect(errors_for("buy" => [crossing], "sell" => [recovered])).to be_empty
  end

  it "refuses an unknown category, and more rules than the form offers" do
    expect(errors_for("category" => "foreign_exchange", "buy" => [oversold] * 4).size).to eq(2)
  end

  it "needs as many bars as its slowest indicator" do
    slow = { "indicator_kind" => "sma", "period" => 200, "output" => "value", "comparator" => "is_above",
             "compare_kind" => "price" }

    expect(described_class.build("buy" => [oversold, slow]).rows_needed).to eq(205)
  end

  describe Arena::RuleTemplate do
    templates = described_class.all.index_by(&:key)

    templates.each do |key, template|
      it "offers a valid rulebook for #{key}" do
        expect(Arena::Rulebook.build(template.config).tap(&:validate).errors.full_messages).to be_empty
      end

      it "knows #{key} by its rules, which hold no period that the form wouldn't send", :aggregate_failures do
        series = template.rulebook.rules.flat_map(&:indicator_specs)
        without = series.reject { |spec| IndicatorConfig::REGISTRY[spec.kind.to_sym]&.takes_period? }

        expect(described_class.with_rules_of(template.rulebook)).to eq(template)
        expect(without.map(&:period)).to all(be_nil)
      end

      it "points #{key} to a guide" do
        expect(template.article).to be_present
      end

      it "names #{key} in both languages" do
        names, pitches = I18n.available_locales.map { |locale| I18n.with_locale(locale) { [template.name, template.pitch] } }
                             .transpose

        expect(names + pitches).to all(be_present)
        expect(pitches.uniq).to eq(pitches)
        expect(names.uniq).to eq(names) unless key == "supertrend" # the same word in French
      end

      it "says what #{key} does with one asset, in both languages", :aggregate_failures do
        rules = I18n.available_locales.map { |locale| I18n.with_locale(locale) { template.rule_on("Coca-Cola") } }

        expect(rules).to all(include("Coca-Cola").and(end_with(".")))
        expect(rules.uniq).to eq(rules)
      end
    end
  end
end

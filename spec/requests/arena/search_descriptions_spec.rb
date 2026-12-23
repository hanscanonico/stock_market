# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What search engines show of the Arena" do
  def description(path)
    get path
    response.parsed_body.at_css("meta[name=description]")["content"]
  end

  context "with finished rounds" do
    before do
      agent = create(:arena_agent, strategy_key: "goldbug", horizon: "week")
      [1, 1, -1, -1, -1].each_with_index do |gap, week|
        create(:arena_round, :on_record, agent: agent, day: Date.new(2026, 9, 7) + (7 * week), return_pct: 1 + gap, rank: 1)
      end
    end

    it "answers with the record so far, in each language", :aggregate_failures do
      expect(description("/alpha-arena")).to include("have beaten the S&P 500 40% of the time so far")
      expect(description("/fr/alpha-arena")).to include("ont battu le S&P 500 dans 40\u00A0% des cas")
      expect(description("/alpha-arena/results"))
        .to start_with("Over 5 trading rounds since Sep 7, 2026,").and include("beat the S&P 500 40% of the time")
      expect(description("/fr/alpha-arena/results")).to start_with("Sur 5 manches depuis le 7 septembre 2026,")
    end

    it "keeps the general text for a length without enough rounds" do
      expect(description("/alpha-arena/results?horizon=month")).to eq(I18n.t("arena.results.seo.description"))
    end
  end

  context "without any finished round or test" do
    it "says what each page is about", :aggregate_failures do
      expect(description("/alpha-arena")).to eq(I18n.t("seo.alpha_arena.description"))
      expect(description("/alpha-arena/results")).to eq(I18n.t("arena.results.seo.description"))
      expect(description("/alpha-arena/examples")).to eq(I18n.t("arena.examples.seo.description"))
    end
  end

  it "counts the tests on a single asset that beat holding it", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY")
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY")
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "BTC-USD", total_return_pct: -10,
                                      final_value: 90_000, max_drawdown_pct: -40)

    expect(description("/alpha-arena/examples"))
      .to include("of 3 tests on a single asset").and include("2 beat simply holding it and 2 had a smaller worst drop")
    expect(description("/fr/alpha-arena/examples")).to include("sur 3 tests d'un seul actif", "2 battent la simple conservation")
  end
end

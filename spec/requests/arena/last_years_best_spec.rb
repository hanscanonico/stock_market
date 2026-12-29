# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena last year's best" do
  let(:year_ends) { %w[2022-12-30 2023-12-29 2024-12-31 2025-12-31 2026-06-30] }

  def grown(*returns) = returns.reduce([100_000.0]) { |values, pct| [*values, values.last * (1 + (pct / 100.0))] }

  # +returns+ and +holding+ are those of 2023, 2024 and 2025, then of the year under way.
  def store(key, symbol, returns, holding: [8, 3, 4, 50], days: year_ends)
    create(:arena_backtest, :example, example_key: key, example_symbol: symbol,
                                      starts_on: Date.parse(days.first), ends_on: Date.parse(days.last),
                                      equity: days.zip(grown(*returns)), benchmark: days.zip(grown(*holding)))
  end

  def text(css) = response.parsed_body.at_css(css).text.squish

  def rows(label)
    table = response.parsed_body.css("[aria-label]").find { |region| region["aria-label"] == label }
    table.css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  context "with several full years" do
    before do
      store("golden_cross", "SPY", [10, -5, 20, 90])
      store("breakout", "SPY", [5, 10, 1, 0])
      store("rsi_30_70", "SPY", [0, 2, 1, 0])
      store("golden_cross", "QQQ", [10, 5, 3, 0], holding: [8, 8, 10, 0])
      store("breakout", "QQQ", [10, 15, 12, 0], holding: [8, 8, 10, 0])
    end

    it "opens with the count and what chance would give, for visitors and for search engines", :aggregate_failures do
      get arena_last_years_best_path

      tally = "In 1 of 4 cases, the strategy that did best on an asset one year came first again the next. " \
              "One picked at random would have managed about 2."
      expect(text(".arena-lead")).to eq(tally)
      expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(tally)
      expect(response.body).to include("in 2 of the 4 cases, and finished in the last third of the ranking in 2.",
                                       "3 well-known strategies on 2 assets, one at a time, over the full years from 2023 to 2025.")
      expect(response.body).not_to include('content="noindex')
    end

    it "gives the winners' places the next year, with the money split between several" do
      get arena_last_years_best_path

      expect(rows("Where last year's best finished")).to eq([%w[1 1 25%], %w[2 2 50%], %w[3 1 25%]])
    end

    it "compares each year with holding, newest first, without the one under way" do
      get arena_last_years_best_path

      expect(rows("Year by year")).to eq([["2025", "1 of 2", "1 of 2", "+6.50%", "+7.00%"],
                                          ["2024", "0 of 2", "1 of 2", "+2.50%", "+5.50%"]])
    end

    it "follows the winner from year to year, in equal parts between several", :aggregate_failures do
      get arena_last_years_best_path

      expect(rows("What if you moved to last year's best every January?"))
        .to eq([["S&P 500 (SPY)", "$95,950", "$107,120"], ["Nasdaq-100 (QQQ)", "$123,200", "$118,800"]])
      expect(response.parsed_body.css(".arena-beat-holding").map(&:text)).to eq(["$123,200"])
      expect(response.body).to include("beat simply holding on 1 of the 2 assets", "from the start of 2024 to the end of 2025")
    end

    it "speaks French", :aggregate_failures do
      get arena_last_years_best_path(locale: :fr)

      expect(text(".arena-lead")).to eq("La meilleure stratégie d'une année sur un actif a encore fini première l'année suivante " \
                                        "dans 1 cas sur 4. Une stratégie tirée au sort y serait arrivée environ 2 fois.")
      expect(CGI.unescapeHTML(response.body)).to include("a rapporté plus qu'acheter et conserver pour 1 actif sur 2.")
    end

    it "is linked from the tested strategies, each test and each asset", :aggregate_failures do
      [arena_examples_path, arena_example_path("breakout", "spy"), arena_asset_strategies_path("spy")].each do |path|
        get path
        expect(response.body).to include(%(href="#{arena_last_years_best_path}"))
      end
    end
  end

  it "gives level strategies the first place together, by chance too" do
    %w[golden_cross breakout].each { |key| store(key, "SPY", [10, 5, 5, 0]) }
    get arena_last_years_best_path

    expect(text(".arena-lead")).to start_with("In 2 of 2 cases").and end_with("about 2.")
  end

  context "with two strategies tested over the same days" do
    before do
      store("golden_cross", "SPY", [10, -5, 20, 0])
      store("breakout", "SPY", [5, 10, 1, 0])
    end

    it "leaves out a test that a failed renewal left on other days" do
      store("rsi_30_70", "SPY", [50, 50, 50], days: year_ends.first(3) + ["2025-12-30"])
      get arena_last_years_best_path

      expect(rows("Where last year's best finished").map(&:first)).to eq(%w[1 2])
    end

    it "ranks a strategy that started later only in the years it has" do
      store("rsi_30_70", "SPY", [50, 50, 0], days: year_ends.last(4), holding: [3, 4, 50])
      get arena_last_years_best_path

      expect(rows("Year by year").map { |cells| cells.first(2) }).to eq([["2025", "1 of 1"], ["2024", "0 of 1"]])
      expect(rows("Where last year's best finished").size).to eq(3)
    end

    it "leaves an asset with fewer years out of the comparison with holding" do
      %w[golden_cross breakout].each { |key| store(key, "QQQ", [5, 5, 0], days: year_ends.last(4), holding: [3, 4, 50]) }
      get arena_last_years_best_path

      expect(rows("What if you moved to last year's best every January?").map(&:first)).to eq(["S&P 500 (SPY)"])
    end
  end

  context "without two full years" do
    before { %w[golden_cross breakout].each { |key| create(:arena_backtest, :example, example_key: key, example_symbol: "SPY") } }

    it "sends visitors to the tested strategies, without a link back", :aggregate_failures do
      get arena_last_years_best_path
      expect(response).to redirect_to(arena_examples_path)

      get arena_examples_path
      expect(response.body).not_to include(arena_last_years_best_path)
    end
  end
end

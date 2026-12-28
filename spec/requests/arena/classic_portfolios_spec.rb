# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena classic portfolios" do
  let(:days) { %w[2007-06-01 2007-12-31 2008-12-31 2021-12-31 2022-12-30 2023-12-29 2024-06-28] }
  let(:market) { [100_000.0, 104_000.0, 65_520.0, 262_080.0, 214_905.6, 268_632.0, 290_000.0] }

  def store(id, values, **)
    create(:arena_backtest, :classic, example_key: id, equity: days.zip(values), benchmark: days.zip(market),
                                      final_value: values.last, ends_on: Date.new(2024, 6, 28), **)
  end

  def text(css) = response.parsed_body.at_css(css).text.squish
  def description = response.parsed_body.at_css("meta[name=description]")["content"]
  def rows = response.parsed_body.css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  def form_fields = Rack::Utils.parse_nested_query(URI(response.parsed_body.at_css(".arena-offer a")["href"]).query)

  context "with two of them tested" do
    before do
      { "VTI" => "Total Stock Market", "BND" => "Total Bond Market" }
        .each { |symbol, name| create(:etf, symbol: symbol, name: name, asset_values_count: 2) }
      store("permanent", [100_000.0, 103_000.0, 104_030.0, 180_000.0, 156_600.0, 170_000.0, 180_000.0])
      store("sixty_forty", [100_000.0, 102_000.0, 81_600.0, 200_000.0, 166_000.0, 190_000.0, 200_000.0])
    end

    it "says how many beat the S&P 500, for visitors and for search engines", :aggregate_failures do
      get arena_portfolios_path

      answer = "None of these 2 well-known portfolios has made more than the S&P 500 since June 2007. " \
               "All of them had a smaller worst drop."
      expect(text(".arena-lead")).to eq(answer)
      expect(description).to start_with(answer)
      expect(text(".arena-lead + p")).to eq(
        "The 60/40 portfolio made the most: $100,000 became $200,000, against $290,000 in the S&P 500. " \
        "The permanent portfolio fell the least from a high: -13.00%, against -37.00%."
      )
      expect(response.body).not_to include('content="noindex')
    end

    it "ranks them beside the S&P 500, with its two worst years" do
      get arena_portfolios_path

      expect(rows).to eq(
        [["S&P 500 (SPY)", "$290,000", "+6.43%", "-37.00%", "-37.00%", "-18.00%"],
         ["60/40 portfolio 60% US stocks and 40% US bonds", "$200,000", "+4.14%", "-20.00%", "-20.00%", "-17.00%"],
         ["Permanent portfolio 25% US stocks, 25% long-term Treasuries, 25% gold, and 25% Treasury bills",
          "$180,000", "+3.50%", "-13.00%", "+1.00%", "-13.00%"]]
      )
    end

    it "speaks French", :aggregate_failures do
      get arena_portfolios_path(locale: :fr)
      expect(text(".arena-lead")).to eq("Aucun de ces 2 portefeuilles connus n'a fait mieux que le S&P 500 depuis juin 2007. " \
                                        "Tous ont perdu moins que lui dans leur pire baisse.")
      expect(rows.second.first).to eq("Portefeuille 60/40 60 % d'actions américaines et 40 % d'obligations américaines")

      get arena_portfolio_path("60-40", locale: :fr)
      expect(text("h1")).to eq("Le portefeuille 60/40, testé sur de vrais prix")
    end

    it "gives each its own page: whose idea it is, what it holds and what it became", :aggregate_failures do
      get arena_portfolio_path("60-40")

      expect(text("h1")).to eq("The 60/40 portfolio, tested on real prices")
      expect(response.parsed_body.css(".arena-header .arena-rulebook li").map { |line| line.text.squish })
        .to eq(["60% US stocks: Total Stock Market (VTI)", "40% US bonds: Total Bond Market (BND)", "Rebalances on the first trading day of each year"])
      expect(response.parsed_body.css(".arena-header .arena-rulebook a").pluck("href")).to eq(%w[/instruments/VTI /instruments/BND])
      expect(text(".arena-verdict")).to include("$100,000 became $200,000")
      expect(response.parsed_body.title).to start_with("60/40 portfolio: backtest, 2007-2024")
      expect(description).to include("$100,000 became $200,000", "It holds 60%\u00A0US stocks and 40%\u00A0US bonds.")
      expect(response.body).to include(%(href="#{arena_portfolio_path('permanent')}"))
      expect(response.body).not_to include('content="noindex', %(href="#{arena_portfolio_path('ivy')}"))
    end

    it "opens the form on the same mix and dates, beside its result", :aggregate_failures do
      get arena_portfolio_path("60-40")
      expect(form_fields).to include("strategy_key" => "fixed_mix", "starts_on" => "2007-06-01")

      fields = form_fields

      get new_arena_backtest_path(fields)
      expect(text("main")).to include("60/40 portfolio: $100,000 became $200,000 from Jun 1, 2007 to Jun 28, 2024")
      expect(response.parsed_body.at_css("a[href='#{arena_portfolio_path('60-40')}']").text).to eq("See the full result")

      get new_arena_backtest_path(fields.deep_merge("config" => { "rebalance" => "month" }))
      expect(response.body).not_to include(arena_portfolio_path("60-40"))
    end

    it "is linked from the Arena, its tests and the guides on allocation, and offered in the form", :aggregate_failures do
      [alpha_arena_path, arena_examples_path, article_path("portfolio-rebalancing"),
       article_path("asset-allocation-diversification")].each do |path|
        get path
        expect(response.parsed_body.css("main a").pluck("href")).to include(arena_portfolios_path)
      end

      get new_arena_backtest_path
      expect(text("main")).to include("Or from a classic portfolio: 60/40 portfolio · 90/10 portfolio · Three-fund portfolio")
    end

    it "has no page for one without a result, nor for an unknown one", :aggregate_failures do
      %w[ivy nope].each do |slug|
        get arena_portfolio_path(slug)
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  it "counts those that made more and those that fell less", :aggregate_failures do
    store("permanent", [100_000.0, 110_000.0, 60_500.0, 180_000.0, 156_600.0, 170_000.0, 300_000.0])
    store("sixty_forty", [100_000.0, 102_000.0, 81_600.0, 200_000.0, 166_000.0, 190_000.0, 200_000.0])
    get arena_portfolios_path

    expect(text(".arena-lead")).to eq("One of these 2 well-known portfolios has made more than the S&P 500 since June 2007. " \
                                      "One of them had a smaller worst drop.")
    expect(rows.map(&:first)).to match([/\APermanent/, "S&P 500 (SPY)", %r{\A60/40}])
  end

  context "with one that wasn't renewed with the others" do
    before { store("sixty_forty", [100_000.0, 102_000.0, 81_600.0, 200_000.0, 166_000.0, 190_000.0, 200_000.0]) }

    def store_until(date, **)
      late = days[..-2] + [date.iso8601]
      create(:arena_backtest, :classic, example_key: "permanent", data_through: date, equity: late.zip([100_000.0] * late.size), **)
    end

    it "compares them all up to the last day they share", :aggregate_failures do
      Arena::Backtest.classics.update_all(data_through: Date.new(2024, 6, 28))
      store_until(Date.new(2024, 6, 27), benchmark: days.zip(market))
      get arena_portfolios_path

      expect(text("main")).to include("Prices run up to Jun 27, 2024.")
      expect(rows.map(&:second)).to eq(%w[$268,632 $190,000 $100,000])
    end

    it "leaves out a result over a week old" do
      Arena::Backtest.classics.update_all(data_through: Date.new(2024, 6, 28))
      store("ivy", [100_000.0] * 7, data_through: Date.new(2024, 6, 28))
      store_until(Date.new(2024, 6, 20), benchmark: days.zip(market))
      get arena_portfolios_path

      expect(rows.map(&:first)).to match(["S&P 500 (SPY)", %r{\A60/40}, /\AIvy/])
    end
  end

  it "lists what a result was made with, should the percentages have changed since", :aggregate_failures do
    old = Arena::StrategyRegistry.config_for("fixed_mix", mix_config("year", "VTI" => 50, "BND" => 50))
    store("permanent", [100_000.0] * 7)
    store("sixty_forty", [100_000.0, 102_000.0, 81_600.0, 200_000.0, 166_000.0, 190_000.0, 200_000.0], config: old)

    get arena_portfolios_path
    expect(rows.second.first).to eq("60/40 portfolio 50% US bonds and 50% US stocks")
    get arena_portfolio_path("60-40")
    expect(description).to include("It holds 50%\u00A0US bonds and 50%\u00A0US stocks.")
  end

  it "draws two lines if the one that made the most also fell the least" do
    store("permanent", [100_000.0] * 7)
    store("sixty_forty", [100_000.0, 102_000.0, 103_000.0, 104_000.0, 105_000.0, 106_000.0, 107_000.0])

    expect(Arena::ClassicsPage.build(Arena::ClassicPortfolio).chart_data[:datasets].pluck(:name)).to eq(["60/40 portfolio", "S&P 500"])
  end

  it "waits for two of them before it compares", :aggregate_failures do
    store("sixty_forty", [100_000.0, 102_000.0, 81_600.0, 200_000.0, 166_000.0, 190_000.0, 200_000.0])
    get arena_portfolios_path
    expect(response).to redirect_to(arena_examples_path)

    get arena_portfolio_path("60-40")
    expect(response).to have_http_status(:ok)
  end
end

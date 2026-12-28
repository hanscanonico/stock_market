# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena well-known rotations" do
  let(:days) { %w[2007-06-01 2007-12-31 2008-12-31 2021-12-31 2022-12-30 2023-12-29 2024-06-28] }
  let(:market) { [100_000.0, 104_000.0, 65_520.0, 262_080.0, 214_905.6, 268_632.0, 290_000.0] }

  def store(id, values, later:, **)
    create(:arena_backtest, :classic, example_key: id, equity: days.zip(values), benchmark: days.zip(market),
                                      late_starts: %w[2007-06-08 2007-06-15 2007-06-22 2007-06-29].zip(later),
                                      final_value: values.last, ends_on: Date.new(2024, 6, 28), **)
  end

  def text(css) = response.parsed_body.at_css(css).text.squish
  def description = response.parsed_body.at_css("meta[name=description]")["content"]
  def rows = response.parsed_body.css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  def form_fields = Rack::Utils.parse_nested_query(URI(response.parsed_body.at_css(".arena-offer a")["href"]).query)

  before do
    { "SPY" => "S&P 500 Fund", "EFA" => "Foreign Stocks", "AGG" => "Bond Market" }
      .each { |symbol, name| create(:etf, symbol: symbol, name: name, asset_values_count: 2) }
    store("dual_momentum", [100_000.0, 103_000.0, 104_030.0, 180_000.0, 156_600.0, 170_000.0, 180_000.0],
          later: [150_000.0, 120_000.0, 240_000.0, 160_000.0])
    store("sector_rotation", [100_000.0, 102_000.0, 81_600.0, 200_000.0, 166_000.0, 190_000.0, 200_000.0],
          later: [190_000.0, 200_000.0, 210_000.0, 205_000.0])
  end

  it "says how many beat the S&P 500, and how much one of them owes to its first day", :aggregate_failures do
    get arena_rotations_path

    answer = "None of these 2 well-known rotations has made more than the S&P 500 since June 2007. All of them had a smaller worst drop."
    expect(text(".arena-lead")).to eq(answer)
    expect(description).to start_with(answer)
    expect(text(".arena-lead + p")).to eq(
      "Sector rotation made the most: $100,000 became $200,000, against $290,000 in the S&P 500. " \
      "Dual momentum fell the least from a high: -13.00%, against -37.00%."
    )
    expect(text(".arena-lead + p + p")).to eq(
      "The first day counts, as it sets the day of every choice that follows: started up to four weeks later, " \
      "dual momentum would have ended between $120,000 and $240,000."
    )
    expect(response.body).not_to include('content="noindex')
  end

  it "ranks them beside the S&P 500, with what they made from later days" do
    get arena_rotations_path

    expect(rows).to eq(
      [["S&P 500 (SPY)", "$290,000", "—", "+6.43%", "-37.00%", "-37.00%", "-18.00%"],
       ["Sector rotation The best 3 of 9 over 6 months", "$200,000", "$190,000 to $210,000", "+4.14%", "-20.00%", "-20.00%", "-17.00%"],
       ["Dual momentum The best of 2 over 12 months, or AGG",
        "$180,000", "$120,000 to $240,000", "+3.50%", "-13.00%", "+1.00%", "-13.00%"]]
    )
  end

  it "speaks French", :aggregate_failures do
    get arena_rotations_path(locale: :fr)
    expect(text(".arena-lead")).to eq("Aucune de ces 2 rotations connues n'a fait mieux que le S&P 500 depuis juin 2007. " \
                                      "Toutes ont perdu moins que lui dans leur pire baisse.")
    expect(rows.map(&:first).last(2)).to eq(["Rotation sectorielle Les 3 meilleurs de 9 sur 6 mois",
                                             "Dual momentum Le meilleur de 2 sur 12 mois, ou AGG"])

    get arena_rotation_path("dual-momentum", locale: :fr)
    expect(text("h1")).to eq("Le dual momentum : le test sur de vrais prix")
  end

  it "gives each its own page: whose idea it is, its rules, its funds and what it became", :aggregate_failures do
    get arena_rotation_path("dual-momentum")

    expect(text("h1")).to eq("Dual momentum, tested on real prices")
    expect(text(".arena-lead")).to start_with("Gary Antonacci's Global Equities Momentum")
    expect(response.parsed_body.css(".arena-header .arena-rulebook li").map { |line| line.text.squish })
      .to eq(["Holds the asset that rose the most over the last 12 months, among EFA and SPY", "Holds AGG instead if it fell",
              "Chooses again every month, counted from the day it starts"])
    expect(text(".arena-header .arena-rulebook + p"))
      .to eq("Its funds: Foreign Stocks (EFA), S&P 500 Fund (SPY), Bond Market (AGG)")
    expect(text(".arena-verdict")).to include("$100,000 became $180,000")
    expect(response.parsed_body.title).to start_with("Dual momentum: backtest, 2007-2024")
    expect(description).to include("$100,000 became $180,000", "The best of 2 over 12 months, or AGG.")
    expect(response.body).to include(%(href="#{arena_rotation_path('sector-rotation')}"))
    expect(response.body).not_to include('content="noindex', %(href="#{arena_rotation_path('ivy-rotation')}"))
  end

  it "opens the form on the same rotation and dates, beside its result", :aggregate_failures do
    get arena_rotation_path("dual-momentum")
    fields = form_fields
    expect(fields).to include("strategy_key" => "rotation", "starts_on" => "2007-06-01")

    get new_arena_backtest_path(fields)
    expect(text("main")).to include("Dual momentum: $100,000 became $180,000 from Jun 1, 2007 to Jun 28, 2024")
    expect(response.parsed_body.at_css("a[href='#{arena_rotation_path('dual-momentum')}']").text).to eq("See the full result")
    expect(response.parsed_body.at_css("a[href='#{arena_rotations_path}']").text).to eq("All the rotation strategies")

    get new_arena_backtest_path(fields.deep_merge("config" => { "months" => "6" }))
    expect(response.body).not_to include(arena_rotation_path("dual-momentum"))
  end

  it "is linked from the Arena, its tests and the classic portfolios, and offered in the form", :aggregate_failures do
    %w[sixty_forty permanent].each { |id| store(id, market, later: []) }
    [alpha_arena_path, arena_examples_path, arena_portfolios_path].each do |path|
      get path
      expect(response.parsed_body.css("main a").pluck("href")).to include(arena_rotations_path)
    end
    get arena_rotations_path
    expect(response.parsed_body.css("main a").pluck("href")).to include(arena_portfolios_path)

    get new_arena_backtest_path
    expect(text("main")).to include("Or from a well-known rotation: Dual momentum · Sector rotation · Ivy rotation · S&P 500 or bonds")
  end

  it "keeps the two kinds apart", :aggregate_failures do
    get arena_portfolios_path
    expect(response).to redirect_to(arena_examples_path)

    [arena_portfolio_path("dual-momentum"), arena_rotation_path("60-40"), arena_rotation_path("ivy-rotation")].each do |path|
      get path
      expect(response).to have_http_status(:not_found)
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena strategies against each other" do
  # By stock: what RSI left, what MACD left, then what holding left.
  let(:results) do
    { "KO" => [90_000, 60_000, 80_000], "PEP" => [150_000, 125_000, 160_000], "MCD" => [100_000.4, 100_000, 300_000],
      "NVDA" => [50_000, 500_000, 4_000_000], "PG" => [120_000, 85_000, 130_000] }
  end
  let(:path) { "/alpha-arena/compare/rsi-vs-macd" }

  def rows(table) = table.css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  def tables = response.parsed_body.css("table")
  def lead = response.parsed_body.at_css(".arena-lead").text.squish

  before do
    templates = %w[rsi_30_70 macd_crossover].map { |key| Arena::RuleTemplate.find(key) }
    allow(Arena::RuleTemplate).to receive(:all).and_return(templates)
    results.each do |symbol, (rsi, macd, holding)|
      asset = Asset.find_by(symbol: symbol) || create(:stock, symbol: symbol)
      asset.update!(name: "#{symbol} Inc.")
      { "rsi_30_70" => [rsi, 4, 3], "macd_crossover" => [macd, 40, 10] }.each do |key, (value, closed, won)|
        create(:arena_stock_result, example_key: key, example_symbol: symbol, final_value: value, holding_value: holding,
                                    closed_trades_count: closed, winning_trades_count: won)
      end
    end
    allow(Arena::StockResult).to receive(:stocks).and_return(Asset.where(symbol: results.keys))
  end

  it "opens with the one that made more on the most stocks, compared to the dollar", :aggregate_failures do
    get path

    expect(lead).to eq("On 5 US stocks over ten years, “RSI 30 to 70” made more than “MACD crossover” on 60% of them. " \
                       "Simply holding made more than both on 80%.")
    expect(response.parsed_body.at_css("h1").text).to eq("RSI vs MACD: which strategy works better?")
    expect(response.parsed_body.at_css("title").text).to start_with("RSI vs MACD, Tested on 5 US Stocks")
    expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(lead)
    expect(response.body).not_to include('content="noindex')
  end

  it "names the second one first if it did better, and no winner of a close finish", :aggregate_failures do
    Arena::StockResult.where(example_key: "macd_crossover").update_all(final_value: 110_000)
    get path
    expect(lead).to start_with("On 5 US stocks over ten years, “MACD crossover” made more than “RSI 30 to 70” on 60% of them.")

    Arena::StockResult.where(example_symbol: "MCD").update_all(final_value: 100_000)
    get path
    expect(lead).to include("“RSI 30 to 70” and “MACD crossover” finished almost level: the first made more on 40% of them, " \
                            "and the second on 40%.")
  end

  it "sets them side by side with holding" do
    get path

    expect(rows(tables[0])).to eq(
      [["Typical final amount", "$100,000", "$100,000", "$160,000"],
       ["Average final amount", "$102,000", "$174,000", "$934,000"],
       ["Stocks where it made more than holding", "20%", "0%", "—"], ["Stocks where it lost money", "40%", "40%", "20%"],
       ["Typical worst drop from a high", "-20.00%", "-20.00%", "-30.00%"], ["Typical time invested", "60%", "60%", "100%"],
       ["Typical number of trades closed", "4", "40", "—"], ["Share of all its trades closed at a gain", "75%", "25%", "—"]]
    )
  end

  it "rounds up a typical number of trades halfway between two" do
    Arena::StockResult.where(example_symbol: "PG").delete_all
    Arena::StockResult.where(example_key: "rsi_30_70", example_symbol: %w[KO PEP]).update_all(closed_trades_count: 3)
    get path

    expect(rows(tables[0])).to include(["Typical number of trades closed", "4", "40", "—"])
  end

  it "splits the stocks by what holding them did, and lists the widest gaps", :aggregate_failures do
    get path

    expect(rows(tables[1])).to eq([["Lost money", "1", "100%", "0%"], ["Gained, but didn't double", "2", "100%", "0%"],
                                   ["Made 2 to 4 times the money", "1", "0%", "0%"],
                                   ["Made 4 times the money or more", "1", "0%", "100%"]])
    expect(rows(tables[2])).to eq([["KO Inc.", "$90,000", "$60,000"], ["PG Inc.", "$120,000", "$85,000"],
                                   ["PEP Inc.", "$150,000", "$125,000"]])
    expect(rows(tables[3])).to eq([["NVDA Inc.", "$50,000", "$500,000"]])
  end

  it "stops at five stocks in a list, the widest gaps first", :aggregate_failures do
    6.times do |index|
      create(:stock, symbol: "T#{index}", name: "Test #{index}")
      { "rsi_30_70" => 200_000 + index, "macd_crossover" => 50_000 }.each do |key, value|
        create(:arena_stock_result, example_key: key, example_symbol: "T#{index}", final_value: value)
      end
    end
    get path

    expect(rows(tables[2]).map(&:first)).to eq(["Test 5", "Test 4", "Test 3", "Test 2", "Test 1"])
    expect(response.parsed_body.text).to include("from Dec 21, 2016 to Dec 21, 2026")
  end

  it "gives the rules of both, and leads to the other comparisons", :aggregate_failures do
    get path

    expect(response.parsed_body.css("li").map { |item| item.text.squish })
      .to include("Buys when its 14-day RSI is below 30", "Buys when its MACD crosses above its signal line")
    expect(response.parsed_body.css("a").pluck("href"))
      .to include("/alpha-arena/buy-and-hold", "/alpha-arena/examples/rsi-30-70", "/alpha-arena/compare/macd-vs-ema-crossover")
  end

  it "is in French too" do
    get "/fr#{path}"

    expect(lead).to start_with("Sur 5 actions américaines en dix ans, « RSI de 30 à 70 » a rapporté plus que")
  end

  it "forgets a stock whose symbol changed since its test", :aggregate_failures do
    Asset.find_by(symbol: "NVDA").update!(symbol: "NVDX")
    allow(Arena::StockResult).to receive(:stocks).and_return(Asset.where(symbol: %w[KO PEP MCD PG]))
    get path

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("NVDA")
  end

  it "waits for the study, and knows only its own pairs", :aggregate_failures do
    get "/alpha-arena/compare/rsi-vs-nothing"
    expect(response).to have_http_status(:not_found)

    Arena::StockResult.delete_all
    get path
    expect(response).to redirect_to(arena_examples_path)
  end

  describe "the links to it" do
    it "is on both strategies' pages, the buy-and-hold study and the sitemap", :aggregate_failures do
      create(:arena_backtest, :example, example_key: "macd_crossover")
      ["/alpha-arena/examples/macd-crossover", "/alpha-arena/buy-and-hold"].each do |page|
        get page
        expect(response.parsed_body.css("a").pluck("href")).to include(path)
      end
      entries = Nokogiri::XML(Sitemaps::DocumentService.call).remove_namespaces!.css("url")
      dates = entries.to_h { |entry| [entry.at_css("loc").text, entry.at_css("lastmod")&.text] }
      expect(dates).to include("https://vantage-ledger.com#{path}" => "2026-12-21",
                               "https://vantage-ledger.com/fr#{path}" => "2026-12-21")

      Arena::StockResult.delete_all
      expect(Sitemaps::DocumentService.call(fresh: true)).not_to include(path)
    end
  end

  describe Arena::StrategyPair do
    it "compares two strategies we offer, each with a name in both languages", :aggregate_failures do
      allow(Arena::RuleTemplate).to receive(:all).and_call_original
      Arena::StrategyPair::ALL.each do |pair|
        expect(pair.templates.compact.size).to eq(2), pair.slug
        I18n.available_locales.each { |locale| expect(I18n.exists?("arena.compare.pairs.#{pair.slug}", locale)).to be(true), pair.slug }
      end
    end
  end
end

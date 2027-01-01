# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sitemaps::DocumentService do
  subject(:xml) { described_class.call }

  let(:site) { "https://vantage-ledger.com" }
  let(:ns) { { "s" => "http://www.sitemaps.org/schemas/sitemap/0.9", "xhtml" => "http://www.w3.org/1999/xhtml" } }
  let(:doc) { Nokogiri::XML(xml) }
  let(:locs) { doc.xpath("//s:loc", ns).map(&:text) }

  before do
    create(:stock, symbol: "AAPL", name: "Apple Inc.")
    create(:stock, symbol: "MSFT", name: "Microsoft Corp.")
  end

  def alternates(loc)
    doc.xpath("//s:url[s:loc='#{loc}']/xhtml:link[@rel='alternate']", ns).to_h { |l| [l["hreflang"], l["href"]] }
  end

  it "keeps its answer until asked for a fresh one", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    described_class.call
    create(:stock, symbol: "NEWCO")

    expect(described_class.call).not_to include("NEWCO")
    expect(described_class.call(fresh: true)).to include("NEWCO")
    expect(described_class.call).to include("NEWCO")
  end

  it "lists the record days of the stocks and coins that have prices", :aggregate_failures do
    coin = create(:crypto, symbol: "BTC-USD")
    [Asset.find_by_symbol("AAPL"), coin].each { |asset| create(:stock_value, asset: asset, date: Date.new(2026, 12, 23)) }

    expect(doc.at_xpath("//s:url[s:loc='#{site}/best-and-worst-days/AAPL']/s:lastmod", ns).text).to eq("2026-12-23")
    expect(alternates("#{site}/best-and-worst-days/AAPL")).to include("fr" => "#{site}/fr/best-and-worst-days/AAPL")
    expect(locs).to include("#{site}/best-and-worst-days/BTC-USD")
    expect(locs).not_to include("#{site}/best-and-worst-days/MSFT")
  end

  it "lists the large falls of the stocks that have prices", :aggregate_failures do
    [Asset.find_by_symbol("AAPL"), create(:crypto, symbol: "BTC-USD")].each { |asset| create(:stock_value, asset: asset, date: Date.new(2026, 12, 23)) }

    expect(doc.at_xpath("//s:url[s:loc='#{site}/drawdowns/AAPL']/s:lastmod", ns).text).to eq("2026-12-23")
    expect(alternates("#{site}/drawdowns/AAPL")).to include("fr" => "#{site}/fr/drawdowns/AAPL")
    expect(locs).not_to include("#{site}/drawdowns/MSFT", "#{site}/drawdowns/BTC-USD")
  end

  it "lists only the chosen questions of what happened next, for the assets with enough closes", :aggregate_failures do
    days = (Date.new(2026, 1, 1)..Date.new(2026, 12, 23)).select(&:on_weekday?)
    seed_asset_values(Asset.find_by_symbol("AAPL"), days.last(201))
    seed_asset_values(create(:index, symbol: "^GSPC"), days.last(201).first(200))
    seed_asset_values(Asset.find_by_symbol("MSFT"), days.last(200))
    questions = locs.grep(%r{/what-happened-next/})

    expect(locs).to include("#{site}/what-happened-next", "#{site}/fr/what-happened-next")
    expect(questions).to include("#{site}/what-happened-next/AAPL/falls-10-percent-in-a-week",
                                 "#{site}/fr/what-happened-next/AAPL/death-cross")
    expect(questions.size).to eq(2 * MarketEvent::INDEXED["AAPL"].size)
    expect(doc.at_xpath("//s:url[s:loc='#{site}/what-happened-next/AAPL/rsi-under-30']/s:lastmod", ns).text).to eq("2026-12-23")
    expect(questions.grep(/MSFT|GSPC|rises-/)).to be_empty
  end

  it "lists the ready pairs laid over each other whose assets have prices, and never a visitor's own", :aggregate_failures do
    create(:stock_value, asset: create(:index, symbol: "^GSPC"), date: Date.new(2026, 12, 23))
    create(:stock_value, asset: create(:stock, symbol: "NVDA"), date: Date.new(2026, 12, 22))
    pairs = locs.grep(%r{/then-and-now})

    expect(pairs).to match_array(%w[/then-and-now /then-and-now/stock-market-vs-1929 /then-and-now/stock-market-vs-1987]
                                       .flat_map { ["#{site}#{it}", "#{site}/fr#{it}"] })
    expect(doc.at_xpath("//s:url[s:loc='#{site}/then-and-now/stock-market-vs-1929']/s:lastmod", ns).text).to eq("2026-12-23")
  end

  it "lists the about page" do
    expect(locs).to include("#{site}/about")
  end

  it "lists the stock picks race of the year under way once, and each other year at its own address", :aggregate_failures do
    others = StockPicksRaces.years - [StockPicksRaces.current_year]

    expect(locs).to include("#{site}/stock-picks-race", *others.map { "#{site}/stock-picks-race/#{it}" })
    expect(locs).not_to include("#{site}/stock-picks-race/#{StockPicksRaces.current_year}")
  end

  it "lists the ready-made screens and the pages in another currency" do
    expect(locs).to include("#{site}/screeners/oversold-stocks", "#{site}/us-stocks-in-euros", "#{site}/sp-500-in-euros")
  end

  it "includes asset URLs" do
    expect(locs).to include("#{site}/instruments/AAPL", "#{site}/instruments/MSFT")
  end

  it "lists the pages of public, active agents in both languages" do
    create(:arena_agent, slug: "momentum-day")

    expect(alternates("#{site}/alpha-arena/momentum-day")).to include("fr" => "#{site}/fr/alpha-arena/momentum-day")
    expect(locs).to include("#{site}/fr/alpha-arena/momentum-day")
  end

  it "leaves out private and retired agents, whose pages redirect anonymous visitors away" do
    create(:arena_agent, :private_agent, slug: "my-sandbox")
    create(:arena_agent, slug: "retired-agent", active: false)

    expect(xml).not_to include("my-sandbox", "retired-agent")
  end

  it "lists each finished year of the best and worst stocks" do
    create(:stock, current_price_date: Date.new(2026, 12, 31))

    expect(xml).to include("<loc>#{site}/best-performing-stocks/2025</loc>", "<loc>#{site}/fr/best-performing-stocks/2026</loc>")
  end

  it "lists each finished month of the best and worst stocks", :aggregate_failures do
    create(:stock, current_price_date: Date.new(2026, 12, 22))

    expect(xml).to include("<loc>#{site}/best-performing-stocks/2025/01</loc>", "<loc>#{site}/fr/best-performing-stocks/2026/11</loc>")
    expect(xml).not_to include("/best-performing-stocks/2026/12", "/best-performing-stocks/2024/12")
  end

  it "lists each finished quarter of the stocks, and those of the markets up to the one under way", :aggregate_failures do
    create(:stock, current_price_date: Date.new(2026, 12, 22))
    seed_asset_values(create(:index, symbol: "^SP500TR"), [Date.new(2025, 12, 31), Date.new(2026, 12, 22)])

    expect(xml).to include("<loc>#{site}/best-performing-stocks/2025/q1</loc>", "<loc>#{site}/fr/best-performing-stocks/2026/q3</loc>",
                           "<loc>#{site}/markets/2026/q1</loc>", "<loc>#{site}/fr/markets/2026/q3</loc>",
                           "<loc>#{site}/markets/2026/q4</loc>", "<loc>#{site}/markets/2026/12</loc>")
    expect(xml).not_to include("/best-performing-stocks/2026/q4", "/best-performing-stocks/2024/q4", "/markets/2027")
  end

  it "lists each finished year, quarter and month of the CAC 40 stocks", :aggregate_failures do
    create(:stock, symbol: "OR.PA", currency: "EUR", current_price_date: Date.new(2026, 12, 22))

    expect(xml).to include("<loc>#{site}/cac-40-stocks/2025</loc>", "<loc>#{site}/fr/cac-40-stocks/2026/q3</loc>", "<loc>#{site}/cac-40-stocks/2025/01</loc>", "<loc>#{site}/fr/cac-40-stocks/2026/11</loc>")
    expect(xml).not_to include("/cac-40-stocks/2026<", "/cac-40-stocks/2026/12", "/cac-40-stocks/2026/q4", "/cac-40-stocks/2024")
  end

  it "lists each finished year, quarter and month of the largest funds", :aggregate_failures do
    create(:etf, symbol: "VOO", current_price_date: Date.new(2026, 12, 22))

    expect(xml).to include("<loc>#{site}/largest-etfs/2025</loc>", "<loc>#{site}/fr/largest-etfs/2026/q3</loc>", "<loc>#{site}/largest-etfs/2025/01</loc>", "<loc>#{site}/fr/largest-etfs/2026/11</loc>")
    expect(xml).not_to include("/largest-etfs/2026<", "/largest-etfs/2026/12", "/largest-etfs/2026/q4", "/largest-etfs/2024")
  end

  it "lists each finished year of the biggest one-day moves", :aggregate_failures do
    create(:stock, current_price_date: Date.new(2026, 12, 22))

    expect(xml).to include("<loc>#{site}/biggest-stock-moves/2025</loc>", "<loc>#{site}/fr/biggest-stock-moves/2025</loc>")
    expect(xml).not_to include("/biggest-stock-moves/2026", "/biggest-stock-moves/2024")
  end

  it "pairs each article's English and French slugs as hreflang twins" do
    cluster = { "en" => "#{site}/articles/how-to-invest-in-stocks",
                "fr" => "#{site}/fr/articles/investir-en-bourse",
                "x-default" => "#{site}/articles/how-to-invest-in-stocks" }

    expect(alternates("#{site}/articles/how-to-invest-in-stocks")).to eq(cluster)
    expect(alternates("#{site}/fr/articles/investir-en-bourse")).to eq(cluster)
  end

  it "lists every article once per language and never a redirecting slug" do
    expected = Article.all.flat_map { |article| article.alternate_urls.values_at("en", "fr") }

    expect(locs).to include(*expected)
    expect(locs).not_to include("#{site}/articles/investir-en-bourse", "#{site}/fr/articles/how-to-invest-in-stocks")
  end

  it "lists the French twin of each localized page with hreflang alternates" do
    cluster = { "en" => "#{site}/instruments/AAPL",
                "fr" => "#{site}/fr/instruments/AAPL",
                "x-default" => "#{site}/instruments/AAPL" }

    expect(alternates("#{site}/instruments/AAPL")).to eq(cluster)
    expect(alternates("#{site}/fr/instruments/AAPL")).to eq(cluster)
    expect(alternates("#{site}/fr")).to include("en" => "#{site}/")
    expect(alternates("#{site}/about")).to be_empty
  end

  describe "lastmod" do
    include ActiveSupport::Testing::TimeHelpers

    def lastmod(loc)
      doc.at_xpath("//s:url[s:loc='#{loc}']/s:lastmod", ns)&.text
    end

    before { travel_to(Date.new(2026, 11, 1)) }

    it "dates each year of the markets from its last close and skips a year without prices", :aggregate_failures do
      create(:stock, symbol: "KO", current_price: 80, current_price_date: Date.new(2026, 12, 21))
      seed_asset_values(create(:commodity, symbol: "GC=F"), [Date.new(2024, 12, 31), Date.new(2025, 12, 31)])

      expect(lastmod("#{site}/fr/markets/2025")).to eq("2025-12-31")
      expect(xml).to include("<loc>#{site}/markets/2025/01</loc>", "<loc>#{site}/fr/markets/2025/12</loc>")
      expect(lastmod("#{site}/markets/2025/01")).to be_nil
      expect(xml).not_to include("/markets/2024", "/markets/2026")
    end

    it "is the last whole month of the more recent index for the holding periods" do
      dates = [Date.new(2015, 1, 30), Date.new(2016, 1, 29), Date.new(2016, 2, 1)]
      seed_asset_values(create(:index, symbol: "^SP500TR"), dates) { { close: 100.0 } }

      expect(lastmod("#{site}/fr/holding-periods")).to eq("2016-01-31")
    end

    context "with price history" do
      before do
        create(:stock_value, asset: Asset.find_by!(symbol: "AAPL"), date: Date.new(2026, 10, 29))
        create(:stock_value, asset: Asset.find_by!(symbol: "AAPL"), date: Date.new(2026, 10, 30))
        create(:stock_value, asset: Asset.find_by!(symbol: "MSFT"), date: Date.new(2026, 8, 24))
      end

      it "dates an instrument by its newest price bar rather than its last sync" do
        Asset.find_by!(symbol: "AAPL").update!(last_synced_at: Time.current)

        expect(lastmod("#{site}/instruments/AAPL")).to eq("2026-10-30")
        expect(lastmod("#{site}/fr/instruments/AAPL")).to eq("2026-10-30")
        expect(lastmod("#{site}/instruments/MSFT")).to eq("2026-08-24")
      end

      it "dates a popular comparison by the newest session both assets have, and leaves out the rest", :aggregate_failures do
        expect(lastmod("#{site}/compare/aapl-vs-msft")).to eq("2026-08-24")
        expect(lastmod("#{site}/fr/compare")).to eq("2026-08-24")
        expect(locs).not_to include("#{site}/compare/nvda-vs-amd")
      end

      it "dates a group of stocks by the newest session of one of them, and leaves out a group without any", :aggregate_failures do
        create(:stock_value, asset: create(:stock, symbol: "XOM"), date: Date.new(2026, 10, 1))

        expect(lastmod("#{site}/stocks/magnificent-seven")).to eq("2026-10-30")
        expect(lastmod("#{site}/fr/stocks")).to eq("2026-10-30")
        expect(locs).not_to include("#{site}/stocks/restaurants")
      end

      it "dates a type of funds the same way", :aggregate_failures do
        create(:stock_value, asset: create(:etf, symbol: "GLD"), date: Date.new(2026, 10, 1))

        expect(lastmod("#{site}/etfs/gold-and-commodities")).to eq("2026-10-01")
        expect(lastmod("#{site}/fr/etfs")).to eq("2026-10-01")
        expect(locs).not_to include("#{site}/etfs/dividend")
      end

      it "dates the home page by the newest price bar of any instrument" do
        expect(lastmod("#{site}/")).to eq("2026-10-30")
        expect(lastmod("#{site}/fr")).to eq("2026-10-30")
      end
    end

    it "omits the date of an instrument with no price bars" do
      expect(locs).to include("#{site}/instruments/AAPL")
      expect(lastmod("#{site}/instruments/AAPL")).to be_nil
    end

    context "with no price bars anywhere" do
      it "omits the date of the home page" do
        expect(lastmod("#{site}/")).to be_nil
      end
    end

    context "with Arena snapshots" do
      let(:active) { create(:arena_agent, slug: "active-agent") }
      let(:idle) { create(:arena_agent, slug: "idle-agent") }

      before do
        create(:arena_snapshot, round: create(:arena_round, agent: active), date: Date.new(2026, 10, 31))
        create(:arena_snapshot, round: create(:arena_round, agent: idle), date: Date.new(2026, 10, 2))
        create(:arena_agent, slug: "new-agent")
        create(:arena_snapshot, round: create(:arena_round, agent: create(:arena_agent, :private_agent)),
                                date: Date.new(2026, 11, 1))
      end

      it "dates an agent page by its newest changed snapshot" do
        expect(lastmod("#{site}/alpha-arena/active-agent")).to eq("2026-10-31")
        expect(lastmod("#{site}/fr/alpha-arena/idle-agent")).to eq("2026-10-02")
      end

      it "dates the stop-loss tests by their newest price" do
        allow(Arena::ExitLimitResult).to receive(:examples).and_return([Arena::Example.find("golden_cross", "SPY")])
        [nil, *Arena::ExitLimitResult::LEVELS[:stop_loss]].each do |stop_loss|
          create(:arena_exit_limit_result, stop_loss: stop_loss, data_through: Date.new(2026, 10, 30))
        end

        expect(lastmod("#{site}/fr/alpha-arena/stop-loss")).to eq("2026-10-30")
      end

      it "lists an asset's page once two strategies can be compared on it", :aggregate_failures do
        create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "BTC-USD")
        create(:arena_backtest, :example, example_key: "breakout", example_symbol: "BTC-USD")
        create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY")

        expect(lastmod("#{site}/fr/alpha-arena/strategies/btc-usd")).to eq("2025-04-30")
        expect(locs).not_to include("#{site}/alpha-arena/strategies/spy")
      end

      it "lists the classic strategies that were tested, and dates each comparison by the last day they share", :aggregate_failures do
        { "sixty_forty" => 30, "permanent" => 29, "dual_momentum" => 28, "sector_rotation" => 30 }.each do |key, day|
          create(:arena_backtest, :classic, example_key: key, data_through: Date.new(2026, 10, day))
        end

        expect(lastmod("#{site}/fr/alpha-arena/portfolios")).to eq("2026-10-29")
        expect(lastmod("#{site}/alpha-arena/portfolios/60-40")).to eq("2026-10-30")
        expect(lastmod("#{site}/alpha-arena/rotations")).to eq("2026-10-28")
        expect(lastmod("#{site}/fr/alpha-arena/rotations/sector-rotation")).to eq("2026-10-30")
        expect(locs).not_to include("#{site}/alpha-arena/portfolios/ivy", "#{site}/alpha-arena/rotations/ivy-rotation")
      end

      it "dates the win rates by the newest price of the tests" do
        { "golden_cross" => 9, "breakout" => 8, "rsi_30_70" => 2, "macd_crossover" => 3 }.each do |key, won|
          create(:arena_backtest, :example, :often_right, example_key: key, example_symbol: "SPY", winning_trades_count: won,
                                                          data_through: Date.new(2026, 10, 30))
        end

        expect(lastmod("#{site}/fr/alpha-arena/win-rate")).to eq("2026-10-30")
      end

      it "dates the strategies' positions by the newest price of the tests" do
        travel_to Time.utc(2026, 10, 31, 12)
        %w[golden_cross breakout].each do |key|
          create(:arena_backtest, :example, example_key: key, example_symbol: "SPY", data_through: Date.new(2026, 10, 30))
        end

        expect(lastmod("#{site}/fr/alpha-arena/signals")).to eq("2026-10-30")
      end

      it "dates the falls by the newest price of the tests" do
        create(:arena_backtest, :example, example_symbol: "SPY", data_through: Date.new(2026, 10, 30))

        expect(lastmod("#{site}/fr/alpha-arena/market-falls")).to eq("2026-10-30")
      end

      it "dates the trading costs by the newest price of the tests" do
        %w[golden_cross breakout].each do |key|
          create(:arena_backtest, :example, example_key: key, example_symbol: "SPY", data_through: Date.new(2026, 10, 30),
                                            sides: { "2025-04-30" => "buy" })
        end

        expect(lastmod("#{site}/fr/alpha-arena/trading-costs")).to eq("2026-10-30")
      end

      it "has the ranking of the strategies once three assets have several", :aggregate_failures do
        pairs = %w[SPY QQQ GLD].product(%w[golden_cross breakout rsi_2 rsi_30_70])
        pairs.first(8).each { |symbol, key| create(:arena_backtest, :example, example_symbol: symbol, example_key: key) }
        expect(described_class.call).not_to include("best-strategy")

        pairs.last(4).each { |symbol, key| create(:arena_backtest, :example, example_symbol: symbol, example_key: key) }
        expect(lastmod("#{site}/alpha-arena/best-strategy")).to eq("2025-04-30")
      end

      it "has the comparison with random dates once twenty tests have it", :aggregate_failures do
        tests = %w[SPY QQQ GLD TLT].product(%w[golden_cross breakout rsi_2 rsi_30_70 macd_crossover]).map do |symbol, key|
          create(:arena_backtest, :example, example_symbol: symbol, example_key: key)
        end
        expect(described_class.call).not_to include("skill-or-luck")

        tests.each { |test| test.update!(random_beaten_pct: 40) }
        expect(lastmod("#{site}/fr/alpha-arena/skill-or-luck")).to eq("2025-04-30")
      end

      it "has the page about last year's best once the tests cover two full years", :aggregate_failures do
        years = { starts_on: Date.new(2023, 10, 30), ends_on: Date.new(2026, 10, 30) }
        create(:arena_backtest, :example, example_symbol: "SPY", **years)
        expect(described_class.call).not_to include("last-years-best")

        create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY", **years)
        expect(lastmod("#{site}/alpha-arena/last-years-best")).to eq("2026-10-30")
      end

      it "has the famous strategies since their book once each has its test", :aggregate_failures do
        books = Arena::Book.all
        books.drop(1).each { |book| store_book_test(book, through: Date.new(2026, 10, 30)) }
        expect(described_class.call).not_to include("since-the-book")

        store_book_test(books.first, through: Date.new(2026, 10, 30))
        expect(lastmod("#{site}/fr/alpha-arena/since-the-book")).to eq("2026-10-30")
      end

      it "dates the tests of other settings by their newest price" do
        allow(Arena::SettingResult).to receive(:examples).and_return([Arena::Example.find("200_day_average", "SPY")])
        create(:arena_setting_result, :with_moves, data_through: Date.new(2026, 10, 30))

        expect(lastmod("#{site}/fr/alpha-arena/indicator-settings")).to eq("2026-10-30")
      end

      it "ignores snapshots that repeat the previous value, as they do on a closed market" do
        round = create(:arena_round, agent: create(:arena_agent, slug: "stock-agent"))
        create(:arena_snapshot, round:, date: Date.new(2026, 10, 29), total_value: 100_000)
        create(:arena_snapshot, round:, date: Date.new(2026, 10, 30), total_value: 101_000)
        create(:arena_snapshot, round:, date: Date.new(2026, 10, 31), total_value: 101_000)
        create(:arena_snapshot, round:, date: Date.new(2026, 11, 1), total_value: 101_000)

        expect(lastmod("#{site}/alpha-arena/stock-agent")).to eq("2026-10-30")
      end

      it "counts the first snapshot of a new round as a change, even at the same value" do
        agent = create(:arena_agent, slug: "new-round-agent")
        create(:arena_snapshot, round: create(:arena_round, :settled, agent:), date: Date.new(2026, 10, 9))
        create(:arena_snapshot, round: create(:arena_round, agent:), date: Date.new(2026, 10, 12))

        expect(lastmod("#{site}/alpha-arena/new-round-agent")).to eq("2026-10-12")
      end

      it "omits the date of an agent with no snapshot" do
        expect(locs).to include("#{site}/alpha-arena/new-agent")
        expect(lastmod("#{site}/alpha-arena/new-agent")).to be_nil
      end

      it "dates the results by the newest settlement, not by the open rounds" do
        create(:arena_snapshot, round: create(:arena_round, :settled), date: Date.new(2026, 10, 26))

        expect(lastmod("#{site}/alpha-arena/results")).to eq("2026-10-26")
      end

      it "lists each finished round once, dated by the day its last agent closed", :aggregate_failures do
        [Date.new(2026, 10, 12), Date.new(2026, 10, 13)].each_with_index do |closed_on, index|
          round = create(:arena_round, :settled, horizon: "two_weeks", ends_on: Date.new(2026, 10, 11), rank: index + 1)
          create(:arena_snapshot, round: round, date: closed_on)
        end

        expect(lastmod("#{site}/alpha-arena/results/two-weeks/2026-10-11")).to eq("2026-10-13")
        expect(locs.grep(%r{/results/.+})).to eq(["#{site}/alpha-arena/results/two-weeks/2026-10-11",
                                                  "#{site}/fr/alpha-arena/results/two-weeks/2026-10-11"])
      end

      it "lists each month with a letter of Claude, its words missing or not", :aggregate_failures do
        round = create(:arena_round, :settled, horizon: "month", ends_on: Date.new(2026, 12, 31), rank: 1)
        create(:arena_letter, round: round, updated_at: Time.zone.local(2027, 1, 5, 6))
        refused = create(:arena_round, :settled, horizon: "month", ends_on: Date.new(2027, 1, 31), rank: 1)
        create(:arena_letter, round: refused, status: "failed", reasons_en: nil, mistakes_fr: nil,
                              updated_at: Time.zone.local(2027, 2, 2, 6))

        expect(locs.grep(%r{alpha-arena/letters/})).to match_array(%W[#{site}/alpha-arena/letters/2026-12
                                                                      #{site}/fr/alpha-arena/letters/2026-12
                                                                      #{site}/alpha-arena/letters/2027-01
                                                                      #{site}/fr/alpha-arena/letters/2027-01])
        expect(lastmod("#{site}/alpha-arena/letters/2026-12")).to eq("2027-01-05")
      end

      it "leaves out a round that nobody was ranked in, since it has no page" do
        create(:arena_snapshot, round: create(:arena_round, :settled, rank: nil), date: Date.new(2026, 10, 12))

        expect(locs.grep(%r{/results/.+})).to be_empty
      end

      it "dates the leaderboard by the newest change of a listed agent" do
        expect(lastmod("#{site}/alpha-arena")).to eq("2026-10-31")
      end
    end

    context "with articles edited on different days" do
      def article(id, french_slug, updated_on)
        Article.new(id: id, category: "crypto", slugs: { en: id, fr: french_slug },
                    published_on: Date.new(2026, 3, 1), updated_on: updated_on)
      end

      before do
        allow(Article).to receive(:all).and_return([article("older", "ancien", Date.new(2026, 3, 18)),
                                                    article("newer", "recent", Date.new(2026, 5, 2))])
      end

      it "dates each article by its last edit" do
        expect(lastmod("#{site}/articles/older")).to eq("2026-03-18")
        expect(lastmod("#{site}/fr/articles/recent")).to eq("2026-05-02")
      end

      it "dates the articles index by its newest article" do
        expect(lastmod("#{site}/articles")).to eq("2026-05-02")
      end
    end

    it "omits the date of pages with no recorded change history" do
      expect(lastmod("#{site}/investment_simulations")).to be_nil
      expect(lastmod("#{site}/screeners")).to be_nil
    end
  end

  it "generates valid XML with urlset root" do
    expect(xml).to include('xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"')
    expect(xml).to include("<urlset")
    expect(xml).to include("</urlset>")
  end

  it "URL-encodes symbols with special characters" do
    create(:foreign_exchange, symbol: "USD/EUR", name: "US Dollar to Euro")

    expect(xml).to include("USD%2FEUR")
  end
end

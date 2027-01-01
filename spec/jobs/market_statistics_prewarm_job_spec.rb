# frozen_string_literal: true

require "rails_helper"
require "fugit"

RSpec.describe MarketStatisticsPrewarmJob do
  include ActiveSupport::Testing::TimeHelpers

  def reads_of_prices
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, payload| queries << payload[:sql] }
    yield
    queries.grep(/FROM "?asset_values/).size
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

  it "leaves only the sectors to read, at their live prices, to the first visitor in either language", :aggregate_failures do
    %w[^GSPC ^FCHI ^SP500TR].each do |symbol|
      seed_steady_closes(create(:index, symbol: symbol, last_synced_at: Time.current), Date.new(2019, 12, 2)..Date.new(2022, 1, 7),
                         "2020-09-01" => 0.7, "2021-01-04" => 1.5)
    end

    expect(reads_of_prices { described_class.perform_now }).to be > 1
    I18n.available_locales.each do |locale|
      expect(reads_of_prices { I18n.with_locale(locale) { MarketStatistics::IndexPage.build.sections } }).to eq(1), locale.to_s
    end
  end

  it "leaves nothing of the monthly plan to work out to the first visitor of the home page in either language", :aggregate_failures do
    Investments::SimulationPage::EXAMPLE_ASSETS.each_value do |symbol|
      seed_steady_closes(create(:etf, symbol: symbol, last_synced_at: Time.current), Date.new(2025, 1, 2)..Date.yesterday, {})
    end
    expect(reads_of_prices { Assets::HomePage.build.plan }).to eq(1)
    Rails.cache.clear

    described_class.perform_now
    I18n.available_locales.each do |locale|
      plan = nil
      expect(reads_of_prices { plan = I18n.with_locale(locale) { Assets::HomePage.build.plan } }).to eq(0), locale.to_s
      expect(plan.invested).to be_positive
    end
  end

  it "leaves no price to read for the numbers of a year to its first visitor" do
    travel_to(Time.utc(2026, 6, 2, 9))
    create(:stock, symbol: "KO", current_price: 80, current_price_date: Date.new(2026, 6, 1))
    %w[^GSPC ^SP500TR].each do |symbol|
      seed_steady_closes(create(:index, symbol: symbol, last_synced_at: Time.current), Date.new(2023, 1, 2)..Date.new(2026, 6, 1),
                         "2025-09-01" => 1.02, "2026-03-02" => 0.97)
    end
    described_class.perform_now

    expect(reads_of_prices { Markets::YearPage.build(year: 2026).numbers.numbers }).to eq(0)
  end

  it "keeps the figures of the questions about past moves" do
    stock = create(:stock, symbol: "NVDA", last_synced_at: Time.current)
    seed_steady_closes(stock, Date.new(2019, 12, 2)..Date.new(2022, 1, 7), "2020-09-01" => 0.7)
    described_class.perform_now

    expect(MarketEvents::MonthLaterService.kept(asset: stock)).to include("falls-10-percent-in-a-week")
  end

  it "goes on with the other assets once one has failed", :aggregate_failures do
    first, second = %w[AAPL NVDA].map { |symbol| create(:stock, symbol: symbol) }
    asked = []
    allow(MarketEvents::MonthLaterService).to receive(:call) { |asset:| (asked << asset) && asset == first && raise("bad history") }

    allow(Sentry).to receive(:capture_exception)

    expect { described_class.perform_now }.not_to raise_error
    expect(asked).to eq([first, second])
    expect(Sentry).to have_received(:capture_exception).with(an_instance_of(RuntimeError), extra: { symbol: "AAPL" })
  end

  it "leaves no ready pair laid over each other to work out to its first visitor" do
    index = create(:index, symbol: "^GSPC", last_synced_at: Time.current)
    seed_steady_closes(index, Date.new(1985, 1, 2)..Date.new(2024, 12, 31), "1987-05-01" => 1.1, "2024-05-01" => 1.1)
    described_class.perform_now

    pair = nil

    expect(reads_of_prices { pair = ThenAndNow::ShowPage.build(slug: "stock-market-vs-1987").pair }).to eq(0)
    expect(pair.older_date).to eq(Date.new(1987, 8, 25))
  end

  it "leaves nothing of either stock picks race to work out to its first visitor", :aggregate_failures do
    create(:asset_sync_run, :completed, category: "stock", finished_at: 1.hour.ago)
    seed_steady_closes(create(:etf, symbol: "SPY", last_synced_at: Time.current), Date.new(2025, 12, 1)..Date.yesterday, {})
    described_class.perform_now

    StockPicksRaces.years.each do |year|
      expect(reads_of_prices { StockPicksRaces::ShowPage.build(year: year).lines }).to eq(0), year.to_s
    end
  end

  it "runs soon after each sync that brings new closes" do
    schedule = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml")).deep_symbolize_keys.fetch(:production)
    syncs = [:catch_up_asset_update, *Asset::CATEGORIES.map { :"daily_asset_update_#{it}" }]
    runs, *syncs = schedule.values_at(:market_statistics_prewarm, *syncs).map { |options| Fugit::Cron.parse(options[:schedule]) }

    waits = syncs.map { |sync| sync.next_time(Time.utc(2026, 12, 28)).then { |start| runs.next_time(start) - start } }
    expect(waits).to all(be_between(5.minutes, 10.minutes))
  end
end

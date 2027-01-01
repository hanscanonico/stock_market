# frozen_string_literal: true

require "rails_helper"

RSpec.describe Markets::YearNumbers do
  include ActiveSupport::Testing::TimeHelpers

  let(:last_session) { Date.new(2026, 12, 21) }
  let(:years) { 2019..2026 }

  before do
    travel_to(Time.utc(2026, 12, 22, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 12, 22, 4))
    create(:stock, symbol: "KO", current_price: 80, current_price_date: last_session)
  end

  def weekdays(from, to) = (from..to).reject { |day| day.saturday? || day.sunday? }

  # A walk of daily moves up to 3% each way, the same on every run.
  def seed_daily(factory, symbol, from: Date.new(2017, 1, 2), to: last_session)
    random = Random.new(181)
    close = 100.0
    seed_asset_values(create(factory, symbol: symbol), weekdays(from, to)) do
      close *= 1 + ((random.rand - 0.49) * 0.06)
      { open: close, close: close }
    end
  end

  # One close on the last weekday of each year since 2017, then one on the last session, each moved by +step+ in %.
  def seed_yearly(factory, symbol, step)
    dates = (2017..2025).map { |year| weekdays(Date.new(year, 12, 24), Date.new(year, 12, 31)).last } << last_session
    seed_asset_values(create(factory, symbol: symbol), dates) do |_date, index|
      { close: 100 * ((1 + (step * (index.even? ? 1 : -0.5) / 100.0))**index) }
    end
  end

  def numbers_of(year) = Markets::YearPage.build(year: year).numbers
  def closes(year) = Markets::PeriodService.call(dates: Date.new(year).all_year)
  def number(year, key) = numbers_of(year)&.numbers&.find { |found| found.key == key }
  def figure(year, key) = number(year, key)&.figures

  context "with every market the numbers draw from" do
    before do
      seed_daily(:index, "^GSPC")
      { "^SP500TR" => [:index, 9], "AGG" => [:etf, 3], "GC=F" => [:commodity, 12], "BTC-USD" => [:crypto, 60],
        "XLE" => [:etf, 20], "XLK" => [:etf, 25], "XLU" => [:etf, 6] }.each { |symbol, (factory, step)| seed_yearly(factory, symbol, step) }
    end

    it "shows the S&P 500 with dividends of the top of the page, which matches its yearly returns" do
      returns = Articles::CalendarReturnsService.call(symbol: "^SP500TR").rows.index_by(&:year)

      years.each do |year|
        page = Markets::YearPage.build(year: year)

        expect(figure(year, :with_dividends)[:change]).to eq(page.headlines&.fetch(:stocks) || returns.fetch(year).change)
        expect(figure(year, :with_dividends)[:change]).to be_within(1e-9).of(returns.fetch(year).change), "in #{year}"
      end
    end

    it "takes the records, the falls and the big daily moves from their pages", :aggregate_failures do
      records = RecordHighs::IndexPage.build.sp500_index
      falls = YearlyFalls::IndexPage.build.sp500_index
      moves = DailyMoves::IndexPage.build.sp500_index

      years.each do |year|
        fall = falls.result.years.fetch(year)
        expect(figure(year, :records)).to eq(count: records.records_in(year))
        expect(figure(year, :fall)).to eq(change: fall.fall, from: fall.from, to: fall.to)
        expect(figure(year, :big_moves)).to eq(count: moves.years.fetch(year).fetch(1).total)
      end
      expect(number(2024, :records).usual).to have_attributes(value: records.average_records(2018).round, years: 2018..2025)
      expect(number(2024, :fall).usual).to have_attributes(value: falls.median_fall, years: 2018..2025)
      expect(number(2024, :big_moves).usual).to have_attributes(value: moves.usual(1).round, years: 2018..2025)
    end

    it "names the best and the worst day of each year, which the page of that day shows" do
      trading_days = Markets::TradingDays.new
      closes = Assets::Value.where(asset: Asset.find_by!(symbol: "^GSPC")).order(:date).pluck(:date, :close)
      changes = closes.each_cons(2).map { |(_, before), (date, close)| [date, ((close / before) - 1) * 100] }

      years.to_a.product(%i[best_day worst_day]).each do |year, key|
        day = figure(year, key)
        shown = Markets::DayPage.build(day: day[:date], trading_days: trading_days).indexes.find { |close| close.index == :sp500 }
        of_year = changes.select { |date, _| date.year == year }.map(&:last)

        expect(day[:change]).to be_within(1e-9).of(shown.change), "#{key} of #{year}"
        expect(day[:change]).to be_within(1e-9).of(key == :best_day ? of_year.max : of_year.min), "#{key} of #{year}"
      end
    end

    it "ranks the markets as the page does, and the sectors as the page of sectors does for a finished year", :aggregate_failures do
      leaders = Sectors::IndexPage.build.history.years.index_by(&:year)

      years.each do |year|
        ranking = Markets::YearPage.build(year: year).ranking.rows
        expect(figure(year, :markets)).to eq(best: ranking.first.symbol, best_change: ranking.first.change,
                                             worst: ranking.last.symbol, worst_change: ranking.last.change)
        next unless (found = leaders[year])

        sectors = figure(year, :sectors)
        expect(sectors.transform_values { it.is_a?(Float) ? it.round(1) : it })
          .to eq(best: found.best.symbol, best_change: found.best.change, worst: found.worst.symbol, worst_change: found.worst.change)
      end
    end

    it "ranks the sectors as the page's own table does" do
      years.each do |year|
        sectors = Markets::YearPage.build(year: year).groups.find { |group| group.key == :sectors }.rows

        expect(figure(year, :sectors)).to include(best: sectors.first.symbol, worst: sectors.last.symbol), "in #{year}"
      end
    end

    it "sets the banks' forecast beside the index without dividends, from the page of forecasts" do
      forecasts = WallStreetForecasts::IndexPage.build.years.index_by(&:year)

      years.each do |year|
        page_change = Markets::YearPage.build(year: year).groups.flat_map(&:rows).find { |row| row.symbol == "^GSPC" }.change

        expect(figure(year, :forecast)).to eq(said: forecasts.fetch(year).said, change: page_change)
        expect(figure(year, :forecast)[:change]).to be_within(1e-6).of(forecasts.fetch(year).change)
      end
    end

    it "measures the usual year with dividends from the first full year of the index to the last before the newest" do
      returns = Articles::CalendarReturnsService.call(symbol: "^SP500TR").rows.select { |row| row.year.between?(2018, 2025) }

      expect(number(2024, :with_dividends).usual).to have_attributes(years: 2018..2025)
      expect(number(2024, :with_dividends).usual.value).to be_within(1e-9).of(returns.sum(&:change) / returns.size)
      expect(described_class::USUAL_SINCE).to eq(1958)
    end

    it "has every number for each year but Claude's, which played no round" do
      years.each do |year|
        expect(numbers_of(year).numbers.map(&:key))
          .to eq(%i[with_dividends records fall best_day worst_day big_moves markets sectors forecast]), "in #{year}"
      end
    end
  end

  describe "Claude in the Arena" do
    let(:opus) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week") }

    before { seed_daily(:index, "^SP500TR") }

    def finished(starts, made:)
      create(:arena_round, agent: opus, horizon: "week", status: "settled", started_on: starts,
                           ends_on: Arena::Calendar.window_for("week", starts)[:ends_on], return_pct: made, benchmark_return_pct: 1)
    end

    it "counts the rounds that ended in the year, which add up to the record on Claude's page", :aggregate_failures do
      finished(Date.new(2025, 11, 3), made: 3)
      finished(Date.new(2026, 11, 2), made: 0).update!(monkeys_beaten: 400)
      finished(Date.new(2026, 11, 9), made: 2).update!(monkeys_beaten: 600)
      page = Arena::ClaudePage.build

      expect([figure(2025, :claude), figure(2026, :claude)]).to eq([{ beaten: 1, finished: 1 }, { beaten: 1, finished: 2 }])
      expect([page.claude.beaten, page.claude.finished]).to eq([2, 3])
      expect(number(2026, :claude).usual.value).to eq(Arena::MonkeyPlace.new(beaten: 500))
      expect(figure(2024, :claude)).to be_nil
    end
  end

  describe "the year under way" do
    def seed_until(day) = seed_daily(:index, "^SP500TR", from: Date.new(2025, 12, 1), to: day)

    def at_session(day)
      travel_to(day.next_day.to_time + 9.hours)
      Asset.find_by!(symbol: "KO").update!(current_price_date: day)
    end

    it "waits for February, and says the numbers are so far until the year's last session is in", :aggregate_failures do
      seed_until(Date.new(2027, 2, 1))
      at_session(Date.new(2027, 1, 29))
      expect(numbers_of(2027)).to be_nil
      expect(numbers_of(2026)).to be_finished

      at_session(Date.new(2027, 2, 1))
      expect(numbers_of(2027)).to have_attributes(finished?: false, last_date: Date.new(2027, 2, 1))
    end

    it "keeps a year so far while its last session is missing" do
      seed_until(Date.new(2026, 12, 30))
      at_session(Date.new(2026, 12, 30))

      expect(numbers_of(2026)).to have_attributes(finished?: false, last_date: Date.new(2026, 12, 30))
    end

    it "keeps a year so far until every market it ranks has the year's last close", :aggregate_failures do
      seed_until(Date.new(2027, 1, 4))
      seed_daily(:commodity, "CL=F", from: Date.new(2025, 12, 1), to: Date.new(2026, 12, 30))
      seed_daily(:etf, "XLE", from: Date.new(2025, 12, 1), to: Date.new(2026, 12, 31))
      at_session(Date.new(2026, 12, 31))
      expect(numbers_of(2026)).to have_attributes(finished?: false, waiting?: true)
      expect(Markets::YearPage.build(year: 2026).title_key).to eq("markets.title_so_far")

      at_session(Date.new(2027, 1, 4))
      expect(numbers_of(2026)).to have_attributes(finished?: true, waiting?: false)
      expect(Markets::YearPage.build(year: 2026).title_key).to eq("markets.title")
    end

    it "waits for a coin's close of December 31 after the last US session", :aggregate_failures do
      seed_daily(:index, "^SP500TR", from: Date.new(2021, 12, 1), to: Date.new(2022, 12, 30))
      coin = create(:crypto, symbol: "BTC-USD")
      seed_asset_values(coin, Date.new(2021, 12, 1)..Date.new(2022, 12, 30)) { { close: 100 } }
      at_session(Date.new(2022, 12, 30))
      expect(numbers_of(2022)).not_to be_finished

      seed_asset_values(coin, [Date.new(2022, 12, 31)]) { { close: 90 } }
      Rails.cache.clear
      expect(numbers_of(2022)).to be_finished
    end

    it "leaves out of the usual year with dividends the year of the page while it is the newest", :aggregate_failures do
      seed_daily(:index, "^SP500TR", to: Date.new(2026, 12, 31))
      at_session(Date.new(2026, 12, 31))
      expect(numbers_of(2026)).to be_finished
      expect(number(2026, :with_dividends).usual.years).to eq(2018..2025)
    end
  end

  it "leaves out the S&P 500 with dividends without its closes" do
    seed_daily(:index, "^GSPC")

    expect(numbers_of(2024).numbers.map(&:key)).to eq(%i[records fall best_day worst_day big_moves forecast])
  end

  it "has nothing to show without US stocks" do
    expect(described_class.build(year: 2026, groups: [], finished: true)).to be_nil
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ExampleBacktestService do
  include ActiveSupport::Testing::TimeHelpers

  let(:whole_list) { Arena::Example.find("crypto_trend") }
  let(:days) { (Date.new(2024, 3, 1)..Date.new(2025, 4, 30)).to_a }

  before do
    %w[BTC-USD ETH-USD SOL-USD XRP-USD].each.with_index(1) do |symbol, n|
      seed_asset_values(create(:crypto, symbol: symbol), days) do |_date, i|
        close = 100 + (Math.sin((i + (n * 9)) / 15.0) * 20) + (i * n * 0.05)
        { open: close, close: close }
      end
    end
  end

  def example = Arena::Backtest.examples.find_by(example_key: "crypto_trend")

  it "stores what the form proposes to a visitor, owned by nobody", :aggregate_failures do
    described_class.call(example: whole_list)

    form = Arena::BacktestForm.build(params: { template: "crypto_trend" }, viewer: nil)
    expect(example).to have_attributes(user: nil, horizon: "continuous", benchmark_symbol: "BTC-USD",
                                       starts_on: Date.iso8601(form.starts_on), data_through: days.last)
    expect(example.final_value).to be_positive
    expect(example.rounds.first.trades).to be_present
    expect(example.benchmark_value).to be_within(1).of(example.benchmark.last.last)
  end

  it "renews the same record, so its address never changes" do
    described_class.call(example: whole_list)
    before = example

    travel_to(8.days.from_now) { described_class.call(example: whole_list) }

    expect(Arena::Backtest.count).to eq(1)
    expect(example).to have_attributes(id: before.id, token: before.token)
    expect(example.rounds.count).to eq(1)
    expect(example.finished_at).to be > before.finished_at
  end

  it "keeps the last result if a refresh fails", :aggregate_failures do
    described_class.call(example: whole_list)
    before = example.attributes
    allow(Arena::ReplayService).to receive(:call).and_raise("out of memory")

    expect { described_class.call(example: whole_list) }.to raise_error("out of memory")
    expect(example.attributes).to eq(before)
  end

  it "keeps no record of the trades a new run no longer has", :aggregate_failures do
    described_class.call(example: whole_list)
    stored = example
    stored.update!(random_beaten_pct: 97)
    expect(stored.trade_record).to be_any

    split = instance_double(Arena::Replay::EvenSplit, points: [], size: 0)
    empty = Arena::Replay::Run.new(rounds: [], skips: {}, data_through: days.last, even_split: split, late_starts: [])
    Arena::BacktestRecordingService.call(backtest: stored, run: empty)

    expect(stored.reload).to have_attributes(trade_record: nil, random_dates: nil)
  end

  it "says which strategy can't run, and why" do
    Assets::Value.delete_all

    expect { described_class.call(example: whole_list) }.to raise_error(ArgumentError, /\Acrypto_trend: /)
  end

  it "is due without a result, after a week, and once the rules change", :aggregate_failures do
    expect(whole_list).to be_due

    described_class.call(example: whole_list)
    expect(whole_list).not_to be_due
    changed = whole_list.template.with(config: whole_list.template.config.merge("top_n" => 5))
    expect(Arena::Example.new(template: changed)).to be_due

    example.update!(finished_at: 7.days.ago + 5.minutes)
    expect(whole_list).to be_due
  end

  context "with years of prices" do
    let(:days) { (Date.new(2021, 3, 1)..Date.new(2025, 4, 30)).to_a }

    it "compares the trades it has just stored with random dates", :aggregate_failures do
      on_bitcoin = Arena::Example.find("crypto_trend", "BTC-USD")
      2.times { described_class.call(example: on_bitcoin) }

      stored = Arena::Backtest.asset_examples.sole
      expect(stored.closed_trades_count).to be >= 5
      expect(stored.random_low_value).to be < stored.random_high_value
      expect(stored.random_dates).to eq(Arena::RandomDatesService.call(stored))
    end
  end

  it "stores the same rules on one asset next to the whole list", :aggregate_failures do
    on_bitcoin = Arena::Example.find("crypto_trend", "BTC-USD")
    described_class.call(example: whole_list)
    2.times { described_class.call(example: on_bitcoin) }

    expect(Arena::Backtest.asset_examples).to contain_exactly(on_bitcoin.result)
    expect(on_bitcoin).not_to be_due
    trades = on_bitcoin.result.rounds.first.trades
    expect(trades.pluck("symbol")).to all(eq("BTC-USD"))
    expect(on_bitcoin.result.trade_record).to have_attributes(closed_trades_count: trades.pluck("side").count("sell"),
                                                              days_invested_pct: be_between(1, 99))
    expect(on_bitcoin.result.max_drawdown_pct).to eq(Arena::BacktestPage.for_example(on_bitcoin.result).max_drawdown)
    expect(example.config).not_to include("symbols")
  end

  context "with a classic portfolio" do
    let(:portfolio) { Arena::Classic.find("sixty_forty") }
    let(:days) { (Date.new(2024, 12, 2)..Date.new(2025, 3, 31)).select(&:on_weekday?) }

    before do
      stub_const("Arena::Classic::STARTS_ON", Date.new(2024, 12, 10))
      { "VTI" => 1, "BND" => 0, "SPY" => 1 }.each do |symbol, step|
        seed_asset_values(create(:etf, symbol: symbol), days) { |_day, i| { close: 100 + (i * step), volume: 1_000 + i } }
      end
    end

    it "runs it from the day they all start on, beside the same mix never rebalanced", :aggregate_failures do
      described_class.call(example: portfolio)

      expect(portfolio.result).to have_attributes(user: nil, strategy_label: "60/40 portfolio", horizon: "continuous",
                                                  starts_on: Date.new(2024, 12, 10), data_through: days.last,
                                                  benchmark_symbol: "SPY", untouched: be_present)
      expect(portfolio.result.rounds.sole.trades.pluck("executed_on").uniq).to eq(%w[2024-12-10 2025-01-01])
      expect(portfolio).not_to be_due
    end

    it "runs a rotation from the same day, with the months that it compares", :aggregate_failures do
      rotation = Arena::Classic.find("stocks_or_bonds")
      past = (Date.new(2023, 12, 4)...days.first).select(&:on_weekday?)
      seed_asset_values(create(:etf, symbol: "AGG"), past + days) { |_day, i| { close: 100, volume: 1_000 + i } }
      seed_asset_values(Asset.find_by_symbol("SPY"), past) { |_day, i| { close: 90 + (i * 0.01), volume: 1_000 + i } }

      described_class.call(example: rotation)

      expect(rotation.result).to have_attributes(strategy_label: "S&P 500 or bonds", starts_on: Date.new(2024, 12, 10),
                                                 config: include("months" => 12, "top_n" => 1, "refuge" => "AGG"))
      expect(rotation.result.rounds.sole.trades.pluck("symbol")).to eq(%w[SPY])
      expect(rotation).not_to be_due
    end

    it "runs a famous strategy's own test from the first day of its funds, without trading costs", :aggregate_failures do
      book = Arena::Book.find("book_ninety_ten")
      seed_asset_values(create(:etf, symbol: "SHY"), days.drop(3)) { |_day, i| { close: 80 + i, volume: 1_000 + i } }

      described_class.call(example: book)

      expect(book.result).to have_attributes(user: nil, example_key: "book_ninety_ten", starts_on: days[4], fees_paid: 0,
                                             config: include("frictionless" => true))
      expect([book.due?, portfolio.result]).to eq([false, nil])
    end

    it "refuses to start it later than the others", :aggregate_failures do
      Asset.find_by_symbol("BND").asset_values.where(date: ...Date.new(2025, 1, 2)).delete_all

      expect { described_class.call(example: portfolio) }.to raise_error(ArgumentError, /\Asixty_forty: /)
      expect(Arena::Backtest.count).to eq(0)
    end
  end
end

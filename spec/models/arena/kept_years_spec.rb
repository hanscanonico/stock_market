# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::KeptYears do
  let(:user) { create(:user) }
  let(:kept) { tested(ends_on: Date.new(2022, 3, 28), kept_until: Date.new(2025, 3, 28), finished_at: 3.days.ago) }

  before { %w[SPY QQQ].each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) } }

  def tested(below: 30, symbols: ["SPY"], **attributes)
    rule = { "indicator_kind" => "rsi", "period" => 14, "output" => "value" }
    rules = { "symbols" => symbols, "buy" => [rule.merge("comparator" => "is_below", "threshold" => below)] }
    create(:arena_backtest, :own_rules, user: user, starts_on: Date.new(2015, 1, 2), ends_on: Date.new(2025, 3, 28),
                                        config: Arena::StrategyRegistry.config_for("custom_rules", rules), **attributes)
  end

  def shown(**attributes)
    tested(kept_for: kept, starts_on: Date.new(2022, 3, 29), ends_on: Date.new(2025, 3, 28), **attributes)
  end

  it "keeps the years after the test until the day asked for", :aggregate_failures do
    years = described_class.of(kept)

    expect([years.from, years.to, years.shown, years.seen_on]).to eq([Date.new(2022, 3, 29), Date.new(2025, 3, 28), nil, nil])
    expect(years).not_to be_seen_before
    expect(described_class.of(tested)).to be_nil
  end

  it "is read from the run that shows them too", :aggregate_failures do
    run = shown(created_at: 1.day.ago)
    expect(described_class.of(run)).to have_attributes(kept: kept, shown_here?: true, shown: run)
    expect(described_class.of(kept)).to have_attributes(shown_here?: false, shown: run)
    expect(described_class.of(kept)).not_to be_seen_before
  end

  it "takes a failed run on them for none" do
    shown(status: "failed")

    expect(described_class.of(kept).shown).to be_nil
  end

  it "marks them as seen once another result on the same assets covered them, before or without the button", :aggregate_failures do
    tested(below: 25, finished_at: 2.days.ago)
    tested(below: 20, finished_at: 1.hour.ago)

    expect(described_class.of(kept)).to be_seen_before
    expect(described_class.of(kept).seen_on).to be_within(1).of(2.days.ago)
    shown(created_at: 1.day.ago)
    expect(described_class.of(kept)).to be_seen_before
  end

  it "keeps them unseen for another result seen only after the button, or on other assets or years", :aggregate_failures do
    shown(created_at: 2.days.ago, finished_at: 2.days.ago)
    tested(below: 25, finished_at: 1.day.ago)
    tested(below: 35, symbols: %w[QQQ], finished_at: 3.days.ago)
    tested(below: 40, ends_on: Date.new(2022, 3, 28), finished_at: 3.days.ago)

    expect(described_class.of(kept)).not_to be_seen_before
  end

  it "matches a whole category only with itself", :aggregate_failures do
    create(:stock, symbol: "S1", asset_values_count: 2)
    category = ->(name, below) { tested(below: below, config: Arena::StrategyRegistry.config_for("custom_rules", { "category" => name, "buy" => kept.config["buy"] }), finished_at: 2.days.ago) }
    kept_etfs = category.call("etf", 30).tap { it.update!(ends_on: Date.new(2022, 3, 28), kept_until: Date.new(2025, 3, 28)) }
    category.call("stock", 25)
    create(:arena_backtest, :succeeded, user: user, starts_on: Date.new(2015, 1, 2), ends_on: Date.new(2025, 3, 28), finished_at: 2.days.ago)
    expect(described_class.of(kept_etfs)).not_to be_seen_before

    category.call("etf", 25)
    expect(described_class.of(kept_etfs)).to be_seen_before
  end

  it "marks the same years as seen for a new version kept after the first one showed them" do
    shown(finished_at: 2.days.ago)
    again = tested(below: 25, ends_on: Date.new(2022, 3, 28), kept_until: Date.new(2025, 3, 28))

    expect(described_class.of(again)).to be_seen_before
  end
end

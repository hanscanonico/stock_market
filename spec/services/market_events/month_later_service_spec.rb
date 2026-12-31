# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketEvents::MonthLaterService do
  # A fall of 11% every 40 sessions, made up the next day.
  let(:closes) { (0...1_100).map { |session| (session % 40) == 39 ? 89.0 : 100.0 + ((session % 40) / 10.0) } }
  let(:stock) { create(:stock, symbol: "NVDA", last_synced_at: Time.current) }

  before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

  def seed(values)
    sessions = 0.step.lazy.map { |back| Date.current - back }.select(&:on_weekday?).first(values.size).reverse
    seed_asset_values(stock, sessions) { |_date, i| { open: values[i], close: values[i] } }
  end

  def month_after(slug)
    MarketEvents::AnswerService.call(asset: stock, event: MarketEvent.find(slug)).rows.find { it.horizon == :month }
  end

  it "gives the share of the page of each move, against that page's share after any day", :aggregate_failures do
    seed(closes)
    cells = described_class.call(asset: stock)
    falls, crosses = %w[falls-10-percent-in-a-week death-cross].map { month_after(it) }

    expect(cells["falls-10-percent-in-a-week"]).to have_attributes(count: 26, share: falls.cases.rise_share, any: falls.any.rise_share)
    expect(cells["death-cross"]).to have_attributes(share: crosses.cases.rise_share, any: crosses.any.rise_share)
    expect(crosses.any.rise_share).not_to eq(falls.any.rise_share)
  end

  it "gives no share under 20 cases, only how many there are" do
    seed(closes.first(330))

    expect(described_class.call(asset: stock)["falls-10-percent-in-a-week"]).to have_attributes(count: 8, share: nil, any: nil)
  end

  it "counts a case less than a month old, but not towards a share" do
    seed(closes.first(800))

    expect(described_class.call(asset: stock)["falls-10-percent-in-a-week"]).to have_attributes(count: 20, share: nil)
  end

  it "keeps the result until the next sync, and never works it out to read it", :aggregate_failures do
    seed(closes)
    expect(described_class.kept(asset: stock)).to be_nil

    result = described_class.call(asset: stock)
    expect(described_class.kept(asset: stock)).to eq(result)

    stock.update!(last_synced_at: 1.hour.from_now)
    expect(described_class.kept(asset: stock)).to be_nil
  end

  it "has nothing for an asset without enough closes, or never synced", :aggregate_failures do
    seed(closes.first(3))
    expect(described_class.call(asset: stock)).to be_nil

    stock.update!(last_synced_at: nil)
    expect(described_class.kept(asset: stock)).to be_nil
  end
end

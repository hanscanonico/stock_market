# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261231200000_correct_false_price_jumps")

RSpec.describe CorrectFalsePriceJumps do
  def migrate = ActiveRecord::Migration.suppress_messages { described_class.new.up }

  def store(asset, bars)
    bars.each { |date, close, volume| create(:stock_value, asset: asset, date: date, close: close, volume: volume || 1_000) }
  end

  def closes(asset) = asset.asset_values.order(:date).pluck(:date, :close)

  it "covers every symbol with misfiled or rescaled bars it was written for" do
    expect(described_class::SYMBOLS).to all(satisfy { |symbol| BarRescale::REGISTRY.key?(symbol) || SymbolsNames::MisfiledBars::RANGES.key?(symbol) })
  end

  context "with Danaher's bars around the Fortive spin-off" do
    let!(:danaher) { create(:stock, symbol: "DHR") }
    let!(:other) { create(:stock, symbol: "AIR.PA") }
    let(:bars) { [[Date.new(2016, 7, 1), 41.8647], [Date.new(2016, 7, 5), 67.4936], [Date.new(2026, 12, 30), 237.23]] }

    before { [danaher, other].each { |asset| store(asset, bars) } }

    it "rescales the bars before it alone, once" do
      2.times { migrate }

      expect(closes(danaher).map(&:last)).to eq([65.5124, 67.4936, 237.23])
      expect(closes(other)).to eq(bars)
    end

    it "leaves them alone if they no longer show the jump" do
      danaher.asset_values.find_by(date: bars.first.first).update!(close: 65.0, high: 65.0, low: 65.0, open: 65.0)

      migrate

      expect(closes(danaher).first.last).to eq(65.0)
    end
  end

  it "puts AvalonBay's last weeks back on its own scale and drops the merged company's bars" do
    avalonbay = create(:stock, symbol: "AVB", last_synced_at: Time.zone.local(2026, 10, 31, 2))
    store(avalonbay, [[Date.new(2026, 7, 10), 191.84], [Date.new(2026, 7, 17), 68.933, 2_793_000],
                      [Date.new(2026, 8, 14), 65.9005], [Date.new(2026, 8, 17), 63.66]])

    migrate

    expect(closes(avalonbay).map(&:last)).to eq([191.84, 192.5299, 184.0601])
    expect(avalonbay.asset_values.find_by(date: Date.new(2026, 7, 17)).volume).to eq(1_000_000)
    expect(avalonbay.reload).to have_attributes(current_price: 184.0601, current_price_date: Date.new(2026, 8, 14),
                                                asset_values_count: 3)
    expect(avalonbay.cache_fingerprint).to eq("#{avalonbay.id}-#{Time.zone.local(2026, 10, 31, 2, 0, 1).to_i}")
  end

  it "deletes the dollar prices filed among the fund's pounds" do
    fund = create(:etf, symbol: "EQQQ.L")
    store(fund, [[Date.new(2014, 9, 22), 60.9591], [Date.new(2014, 9, 23), 99.4557], [Date.new(2014, 9, 24), 61.2639]])

    migrate

    expect(closes(fund).map(&:first)).to eq([Date.new(2014, 9, 22), Date.new(2014, 9, 24)])
  end

  it "does nothing without the assets" do
    expect { migrate }.not_to raise_error
  end
end

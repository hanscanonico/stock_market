# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::UsSession do
  let(:session_date) { Date.new(2026, 12, 18) }

  def priced(symbol, on: session_date, price: 50, **)
    create(:stock, symbol: symbol, current_price: price, current_price_date: on, **)
  end

  it "is the date most US stocks share" do
    priced("AHEAD", on: session_date + 1)
    priced("AAPL")
    priced("KO")

    expect(described_class.new).to have_attributes(date: session_date, stocks: match_array(Asset.where(symbol: %w[AAPL KO])))
  end

  it "keeps to dollar stocks worth a dollar or more" do
    priced("AAPL")
    priced("PENNY", price: 0.99)
    priced("MC.PA", currency: "EUR")
    create(:crypto, symbol: "BTC-USD", current_price: 50, current_price_date: session_date)

    expect(described_class.new.stocks.map(&:symbol)).to eq(%w[AAPL])
  end

  it "has no date before the first prices" do
    create(:stock, current_price_date: nil)

    expect(described_class.new).to have_attributes(date: nil, stocks: be_empty)
  end

  describe ".last_sync_finished_at" do
    def finish(category, at) = create(:asset_sync_run, :completed, category: category, finished_at: at)

    it "is the newest end of a run over the stocks, or over every category, which names none", :aggregate_failures do
      finish("stock", Time.utc(2026, 12, 21, 4))
      expect(described_class.last_sync_finished_at).to eq(Time.utc(2026, 12, 21, 4))

      finish(nil, Time.utc(2026, 12, 21, 11))
      expect(described_class.last_sync_finished_at).to eq(Time.utc(2026, 12, 21, 11))
    end

    it "leaves out the other categories" do
      finish("stock", Time.utc(2026, 12, 21, 4))
      finish("crypto", Time.utc(2026, 12, 21, 5))

      expect(described_class.last_sync_finished_at).to eq(Time.utc(2026, 12, 21, 4))
    end
  end

  describe ".syncing?" do
    it "is true during a run over the stocks or over every category", :aggregate_failures do
      ["stock", nil].each do |category|
        run = create(:asset_sync_run, category: category)
        expect(described_class).to be_syncing
        run.destroy!
      end
    end

    it "is false during a run over another category, and for a run that lost its jobs" do
      create(:asset_sync_run, category: "crypto")
      create(:asset_sync_run, :stalled, category: "stock")

      expect(described_class).not_to be_syncing
    end
  end
end

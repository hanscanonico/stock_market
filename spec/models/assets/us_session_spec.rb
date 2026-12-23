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

  describe "#last_finished_month" do
    it "is the month whose last weekday has reached most stocks", :aggregate_failures do
      { "2026-11-27" => "2026-10-01", "2026-11-30" => "2026-11-01", "2026-12-01" => "2026-11-01", "2027-01-04" => "2026-12-01",
        "2026-05-29" => "2026-05-01" }.each do |day, month|
        Asset.delete_all
        2.times { |i| priced("S#{i}", on: Date.parse(day)) }
        priced("AHEAD", on: Date.parse(day).next_month)

        expect(described_class.new.last_finished_month).to eq(Date.parse(month)), day
      end
    end

    it "waits for the next session after a month whose last weekday is a holiday", :aggregate_failures do
      stock = priced("AAPL", on: Date.new(2027, 5, 28))
      expect(described_class.new.last_finished_month).to eq(Date.new(2027, 4, 1))

      stock.update!(current_price_date: Date.new(2027, 6, 1))
      expect(described_class.new.last_finished_month).to eq(Date.new(2027, 5, 1))
    end

    it "is nil before the first prices" do
      expect(described_class.new.last_finished_month).to be_nil
    end
  end

  describe "#finished_quarters" do
    it "names each quarter by its first day, once its last month is finished", :aggregate_failures do
      stock = priced("AAPL", on: Date.new(2026, 9, 29))
      expect(described_class.new.finished_quarters(since: Date.new(2026, 1, 1))).to eq([Date.new(2026, 1, 1), Date.new(2026, 4, 1)])

      stock.update!(current_price_date: Date.new(2026, 9, 30))
      expect(described_class.new.finished_quarters(since: Date.new(2026, 4, 1))).to eq([Date.new(2026, 4, 1), Date.new(2026, 7, 1)])
    end

    it "is empty before the first prices" do
      expect(described_class.new.finished_quarters(since: Date.new(2026, 1, 1))).to eq([])
    end
  end

  describe "#last_finished_year" do
    it "is the year whose last weekday has reached most stocks", :aggregate_failures do
      { "2026-12-30" => 2025, "2026-12-31" => 2026, "2027-01-04" => 2026, "2022-12-29" => 2021, "2022-12-30" => 2022 }
        .each do |day, year|
          Asset.delete_all
          2.times { |i| priced("S#{i}", on: Date.parse(day)) }
          priced("AHEAD", on: Date.parse(day).next_weekday)

          expect(described_class.new.last_finished_year).to eq(year), day
        end
    end

    it "is nil before the first prices" do
      expect(described_class.new.last_finished_year).to be_nil
    end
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

# frozen_string_literal: true

require "rails_helper"

RSpec.describe NotableEvents::FindService do
  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:sessions) { (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(closes.size) }

  def seed = seed_asset_values(index, sessions) { |_date, i| { open: closes[i], close: closes[i] } }
  def found(since) = described_class.call(since: since)
  def summary(events) = events.map { |event| event.values_at(:kind, :variant, :occurred_on) }

  context "with a rise and then a crash" do
    # A golden cross at 210, a record at 270, a crash at 300 and a death cross at 310.
    let(:closes) { ([100] * 210) + ([110] * 60) + ([120] * 30) + ([50] * 60) + ([54] * 40) }

    before { seed }

    it "finds each event of the pages on or after the day given, at its own date", :aggregate_failures do
      events = found(sessions[200])

      expect(summary(events)).to eq([
        ["cross", "golden", sessions[210]], ["cross", "death", sessions[310]],
        ["correction", "entered", sessions[300]],
        ["bear_market", "entered", sessions[300]],
        ["extreme_day", "best", sessions[210]], ["extreme_day", "worst", sessions[300]]
      ])
      expect(events).to all(include(subject: "^GSPC"))
      expect(events.find { it[:kind] == "correction" }[:facts]).to eq(high_on: sessions[270])
      expect(events.find { it[:variant] == "worst" }[:facts]).to match(change: be_within(0.001).of(-58.333), rank: 1)
    end

    it "leaves out what happened before that day" do
      expect(summary(found(sessions[301]))).to eq([["cross", "death", sessions[310]]])
    end

    it "takes the day itself", :aggregate_failures do
      expect(summary(found(sessions[310]))).to eq([["cross", "death", sessions[310]]])
      expect(summary(found(sessions[300]))).to include(["extreme_day", "worst", sessions[300]])
    end
  end

  context "with falls of 10% one after the other" do
    let(:closes) { ([100] * 20) + [89] + ([120] * 5) + [107] + ([140] * 5) + ([125] * 4) }

    before { seed }

    it "dates the high and the fall before" do
      correction = found(sessions[32]).find { it[:kind] == "correction" }

      expect(correction).to include(occurred_on: sessions[32], facts: { high_on: sessions[27], previous_on: sessions[26] })
    end
  end

  context "with crosses of the same kind before" do
    let(:closes) { ([100] * 210) + ([110] * 60) + ([90] * 100) + ([130] * 100) }

    before { seed }

    it "dates the last one of the same kind" do
      golden = found(sessions[371]).find { it[:kind] == "cross" }

      expect(golden).to include(variant: "golden", facts: { previous_on: sessions[210] })
    end
  end

  context "with records" do
    # Counted from 2024: three months to the day, a day short of three months, six weeks, and three and a half months.
    let(:records) { %w[2024-01-02 2024-04-02 2024-07-01 2024-08-15 2024-12-02].map { Date.iso8601(it) }.zip(101..) }
    let(:sessions) { (Date.new(2023, 1, 2)..Date.new(2024, 12, 31)).select(&:on_weekday?) }
    let(:closes) { sessions.map { |date| records.to_h[date] || (date.year == 2023 ? 100 : 99) } }

    before { seed }

    it "finds the first record in three months or more, with the one before" do
      found_records = found(records[1].first).select { it[:kind] == "record" }

      expect(found_records.map { it.values_at(:occurred_on, :facts) })
        .to eq([[records[1].first, { previous_on: records[0].first }], [records[4].first, { previous_on: records[3].first }]])
    end
  end

  context "with a run of rises" do
    let(:closes) { ([100] * 30) + (1..8).map { 100 + it } }

    before { seed }

    it "dates it at the 7th rise, even found later", :aggregate_failures do
      streak = found(sessions[30]).find { it[:kind] == "streak" }

      expect(streak).to include(subject: "^GSPC", variant: "rises", occurred_on: sessions[36],
                                facts: {})
      expect(found(sessions[37]).pluck(:kind)).not_to include("streak")
    end
  end

  context "with a run of 7" do
    let(:closes) { ([100] * 30) + (1..7).map { 100 - it } }

    before { seed }

    it "finds it on its last day" do
      expect(found(sessions[36]).find { it[:kind] == "streak" }).to include(variant: "falls", occurred_on: sessions[36])
    end
  end

  context "with a run of 6" do
    let(:closes) { ([100] * 30) + (1..6).map { 100 - it } }

    before { seed }

    it "finds nothing" do
      expect(found(sessions[30]).pluck(:kind)).not_to include("streak")
    end
  end

  describe "the Arena" do
    let(:ends_on) { Date.new(2026, 12, 26) }

    def settle(strategy, rank:, horizon: "month", ends: ends_on, return_pct: 1.0)
      agent = create(:arena_agent, strategy_key: strategy, horizon: horizon)
      round = create(:arena_round, :settled, agent: agent, horizon: horizon, started_on: ends - 28, ends_on: ends,
                                             rank: rank, return_pct: return_pct, benchmark_return_pct: 2)
      create(:arena_snapshot, round: round, date: ends + 3)
    end

    it "finds a Claude model first or last of a round of a month or more", :aggregate_failures do
      settle("claude_opus", rank: 1, return_pct: 6)
      settle("momentum_5d", rank: 2)
      settle("claude_haiku", rank: 3, return_pct: -4)

      events = found(ends_on)

      expect(summary(events)).to eq([["arena_round", "first", ends_on], ["arena_round", "last", ends_on]])
      expect(events.first).to include(subject: "month:#{ends_on}")
      expect(events.first[:facts]).to eq(horizon: "month", strategy_key: "claude_opus", return_pct: 6.0,
                                         benchmark_return_pct: 2.0, agents: 3)
      expect(events.last[:facts]).to include(strategy_key: "claude_haiku", return_pct: -4.0)
    end

    it "takes a round of two agents, not one of a single agent" do
      settle("claude_opus", rank: 1)
      settle("claude_opus", rank: 1, horizon: "year")
      settle("momentum_5d", rank: 2, horizon: "year")

      expect(found(ends_on).pluck(:subject, :variant)).to eq([["year:#{ends_on}", "first"]])
    end

    it "looks at the last two rounds of each length" do
      [ends_on, ends_on - 7].each do |ends|
        settle("momentum_5d", rank: 1, ends: ends)
        settle("claude_opus", rank: 2, ends: ends)
        settle("momentum_5d", rank: 3, ends: ends)
      end
      settle("claude_opus", rank: 1, ends: ends_on - 14)
      settle("momentum_5d", rank: 2, ends: ends_on - 14)

      expect(found(ends_on - 14)).to be_empty
    end

    it "leaves out a Claude model in the middle, a week round and a round over before the day", :aggregate_failures do
      settle("momentum_5d", rank: 1)
      settle("claude_opus", rank: 2)
      settle("momentum_5d", rank: 3)
      settle("claude_opus", rank: 1, horizon: "week")
      settle("momentum_5d", rank: 2, horizon: "week")
      settle("claude_opus", rank: 1, horizon: "year", ends: ends_on - 1)
      settle("momentum_5d", rank: 2, horizon: "year", ends: ends_on - 1)

      expect(found(ends_on)).to be_empty
    end

    it "waits for every agent of the round to settle" do
      settle("claude_opus", rank: 1)
      settle("momentum_5d", rank: 2)
      create(:arena_round, horizon: "month", ends_on: ends_on)

      expect(found(ends_on)).to be_empty
    end
  end

  describe "the end of a month" do
    let(:headlines) { { stocks: 1.5, bonds: -0.2, gold: 3.0, bitcoin: -8.0 } }
    let(:measured_to) { { "^SP500TR" => Date.new(2026, 12, 31), "AGG" => Date.new(2026, 12, 31), "GC=F" => Date.new(2026, 12, 31), "BTC-USD" => Date.new(2026, 12, 31) } }
    let(:groups) do
      rows = measured_to.map do |symbol, date|
        Markets::PeriodService::Row.new(symbol: symbol, first_date: date - 30, last_date: date, close: 1, change: 1)
      end
      [Markets::PeriodService::Group.new(key: :all, first_date: nil, last_date: nil, rows: rows)]
    end
    let(:page) { instance_double(Markets::MonthPage, headlines: headlines, groups: groups) }

    before do
      { "^SP500TR" => :index, "AGG" => :etf, "GC=F" => :commodity, "BTC-USD" => :crypto }.each do |symbol, factory|
        create(factory, symbol: symbol).update_columns(current_price_date: Date.new(2026, 12, 31))
      end
      allow(Assets::UsSession).to receive(:new).and_return(instance_double(Assets::UsSession, last_finished_month: Date.new(2026, 12, 1)))
      allow(Markets::PeriodPage).to receive(:at).and_return(page)
    end

    it "finds the last session of each finished month, named by what ends with it", :aggregate_failures do
      events = found(Date.new(2026, 10, 30))

      expect(summary(events)).to eq([["period_end", "month", Date.new(2026, 10, 30)],
                                     ["period_end", "month", Date.new(2026, 11, 30)],
                                     ["period_end", "year", Date.new(2026, 12, 31)]])
      expect(events.last).to include(subject: "2026-12", facts: headlines)
      expect(Markets::PeriodPage).to have_received(:at).with(2026, "11")
      expect(Markets::PeriodPage).to have_received(:at).with(2026, nil)
    end

    it "waits for every figure of the page" do
      allow(page).to receive(:headlines).and_return(nil)

      expect(found(Date.new(2026, 12, 1))).to be_empty
    end

    context "with bitcoin measured to the day before the last one" do
      let(:measured_to) { super().merge("BTC-USD" => Date.new(2026, 12, 30)) }

      it "waits for its last day, as coins trade every day" do
        expect(found(Date.new(2026, 12, 1))).to be_empty
      end
    end

    context "with a month that ends on a Saturday" do
      let(:measured_to) { super().transform_values { Date.new(2026, 10, 30) }.merge("BTC-USD" => bitcoin_to) }
      let(:bitcoin_to) { Date.new(2026, 10, 30) }

      before { Asset.update_all(current_price_date: Date.new(2026, 10, 30)) }

      it "waits for bitcoin's Saturday, after the last session" do
        expect(found(Date.new(2026, 10, 1))).to be_empty
      end

      context "with bitcoin's Saturday in" do
        let(:bitcoin_to) { Date.new(2026, 10, 31) }

        it "notes the last session" do
          expect(found(Date.new(2026, 10, 1)).pluck(:occurred_on)).to eq([Date.new(2026, 10, 30)])
        end
      end
    end

    context "with a market closed on the last day" do
      let(:measured_to) { super().merge("GC=F" => Date.new(2026, 12, 30)) }

      before { Asset.find_by(symbol: "GC=F").update_columns(current_price_date: Date.new(2027, 1, 4)) }

      it "takes its last close once one after it is in" do
        expect(found(Date.new(2026, 12, 1)).pluck(:subject)).to eq(["2026-12"])
      end
    end

    context "with a fund not yet in" do
      let(:measured_to) { super().merge("AGG" => Date.new(2026, 12, 30)) }

      before { Asset.find_by(symbol: "AGG").update_columns(current_price_date: Date.new(2026, 12, 30)) }

      it "waits for it" do
        expect(found(Date.new(2026, 12, 1))).to be_empty
      end
    end
  end
end

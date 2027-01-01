# frozen_string_literal: true

require "rails_helper"

RSpec.describe Contests::LineupService do
  include ActiveSupport::Testing::TimeHelpers

  let(:first_day) { Date.new(2027, 1, 4) }
  let(:contest) { create(:contest, starts_on: first_day) }
  let(:days) { [Date.new(2026, 12, 30), Date.new(2026, 12, 31), first_day] }

  def listed(factory = :stock, currency: "USD", created_at: first_day - 30, **)
    asset = create(factory, currency: currency, created_at: created_at, **)
    seed_asset_values(asset, days)
    asset
  end

  before { travel_to(Time.zone.local(2027, 1, 5, 12)) }

  describe "the monkey" do
    let!(:pool) { Array.new(6) { listed } }

    before do
      listed(:etf)
      listed(currency: "EUR", symbol: "AIR.PA")
      listed(created_at: first_day + 1)
    end

    it "draws five of the US stocks listed on the first day" do
      described_class.call(contest)
      expect(contest.reload.monkey_asset_ids.size).to eq(5)
      expect(contest.monkey_asset_ids - pool.map(&:id)).to be_empty
    end

    it "draws the same five again for the same contest" do
      described_class.call(contest)
      drawn = contest.reload.monkey_asset_ids
      contest.update!(monkey_asset_ids: nil)
      described_class.call(contest)
      expect(contest.reload.monkey_asset_ids).to eq(drawn)
    end

    it "keeps its draw once made" do
      contest.update!(monkey_asset_ids: [pool.first.id])
      described_class.call(contest)
      expect(contest.reload.monkey_asset_ids).to eq([pool.first.id])
    end
  end

  describe "Claude" do
    let(:agent) { create(:arena_agent, strategy_key: "claude_opus", horizon: "month", slug: "claude-opus-month") }
    let(:december) do
      create(:arena_round, :settled, agent: agent, started_on: Date.new(2026, 12, 1), ends_on: Date.new(2026, 12, 31))
    end
    let(:january) { create(:arena_round, agent: agent, started_on: first_day, ends_on: Date.new(2027, 1, 29)) }

    def position(asset, entry_date:, exit_date: nil, round: december)
      create(:arena_position, round: round, asset: asset, entry_date: entry_date, exit_date: exit_date,
                              status: exit_date ? "closed" : "open")
    end

    it "plays with the US stocks and funds its agent held at the last close before the first day" do
      held = [listed, listed(:etf)]
      position(held[0], entry_date: Date.new(2026, 12, 9))
      position(held[1], entry_date: Date.new(2026, 12, 31))
      position(listed, entry_date: Date.new(2026, 12, 2), exit_date: Date.new(2026, 12, 31))
      position(listed, entry_date: first_day, round: january)
      described_class.call(contest)
      expect(contest.reload.claude_asset_ids).to match_array(held.map(&:id))
    end

    it "plays a contest that starts with a new round on what the round before held, not on its first buys" do
      kept = listed
      position(kept, entry_date: Date.new(2026, 12, 9))
      position(listed, entry_date: first_day, round: january)
      described_class.call(contest)
      expect(contest.reload.claude_asset_ids).to eq([kept.id])
    end

    it "reads a round that started in the week before the first day" do
      contest.update_columns(starts_on: Date.new(2027, 1, 6), ends_on: Date.new(2027, 2, 5))
      kept = listed
      position(kept, entry_date: first_day, round: january)
      position(listed, entry_date: Date.new(2027, 1, 6), round: january)
      described_class.call(contest)
      expect(contest.reload.claude_asset_ids).to eq([kept.id])
    end

    it "leaves out an index, a coin or a share priced in another currency" do
      kept = listed
      [kept, listed(:index, symbol: "^GSPC"), listed(currency: "EUR", symbol: "MC.PA")].each do |asset|
        position(asset, entry_date: Date.new(2026, 12, 9))
      end
      described_class.call(contest)
      expect(contest.reload.claude_asset_ids).to eq([kept.id])
    end

    it "sits out if its agent held none of them" do
      december
      described_class.call(contest)
      expect(contest.reload.claude_asset_ids).to eq([])
    end

    it "sits out without a house agent" do
      described_class.call(contest)
      expect(contest.reload.claude_asset_ids).to eq([])
    end
  end

  describe ".due" do
    it "waits for the Arena's turn at the first day's close" do
      contest
      expect(described_class.due(first_day - 1)).to be_empty
      expect(described_class.due(first_day)).to eq([contest])
      expect(described_class.due(nil)).to be_empty
    end

    it "leaves a contest whose lines are drawn" do
      contest.update!(monkey_asset_ids: [], claude_asset_ids: [])
      expect(described_class.due(first_day)).to be_empty
    end
  end
end

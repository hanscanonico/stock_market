# frozen_string_literal: true

require "rails_helper"

RSpec.describe Contests::BoardPage do
  include ActiveSupport::Testing::TimeHelpers

  let(:week) { (Date.new(2027, 1, 4)..Date.new(2027, 1, 8)).to_a }
  let(:contest) { create(:contest, months: 1, starts_on: week.first, monkey_asset_ids: [], claude_asset_ids: []) }
  let!(:spy) { priced("SPY", [100, 101], factory: :etf) }

  def priced(symbol, closes, factory: :stock)
    asset = create(factory, symbol: symbol)
    seed_asset_values(asset, week.first(closes.size)) { |_day, i| { close: closes[i] } }
    asset
  end

  def player(nickname, change)
    stocks = Array.new(5) { |i| priced("#{nickname.upcase}#{i}", [100, 100 + change]) }
    create(:contest_player, contest: contest, nickname: nickname, asset_ids: stocks.map(&:id))
  end

  def page = described_class.build(contest: contest, now: Time.current)

  before { travel_to(Time.zone.local(2027, 1, 5, 23)) }

  it "has no results before New York opens on the first day" do
    player("Sam", 10)
    expect(described_class.build(contest: contest, now: contest.locks_at - 1).results).to be_nil
  end

  it "ranks the players and the S&P 500 at the last close, level lines sharing a place", :aggregate_failures do
    player("Ann", 3)
    player("Bob", -2)
    player("Cy", 3)
    expect(page.ranking.map { [it.place, it.name, it.change.round(2)] })
      .to eq([[1, "Ann", 3.0], [1, "Cy", 3.0], [3, "S&P 500", 1.0], [4, "Bob", -2.0]])
    expect(page.as_of).to eq(week[1])
  end

  it "says that luck puts somebody ahead of the S&P 500 with the figure for the number of players" do
    player("Ann", 3)
    player("Bob", -2)
    expect(page.luck).to eq([:someone, { count: 2, length: "month", since: 2016, share: 73.5 }])
  end

  it "turns the figure round if nobody is ahead" do
    player("Ann", -3)
    player("Bob", -2)
    expect(page.luck).to eq([:nobody, { count: 2, length: "month", since: 2016, share: 26.5 }])
  end

  it "speaks to a player alone" do
    player("Ann", 3)
    expect(page.luck.first).to eq(:alone)
  end

  it "draws the five best players' lines and leaves the others in the legend", :aggregate_failures do
    changes = [5, 4, 3, 2, 1, 0, -1]
    changes.each_with_index { |change, i| player("P#{i}", change) }
    sets = page.chart[:data][:datasets]
    expect(sets.pluck(:label)).to eq([*changes.each_index.map { "P#{it}" }, "S&P 500"])
    expect(sets.pluck(:hidden)).to eq([false, false, false, false, false, true, true, nil])
  end

  it "shows the monkey and Claude once drawn, and leaves out one that sits out", :aggregate_failures do
    monkey = Array.new(5) { |i| priced("MNK#{i}", [100, 110]) }
    contest.update!(monkey_asset_ids: monkey.map(&:id))
    player("Ann", 3)
    expect(page.ranking.map(&:name)).to eq(["The monkey", "Ann", "S&P 500"])
    expect(page.sitting_out).to eq([:claude])
  end

  it "waits for the lines the Arena draws at the first close" do
    contest.update!(monkey_asset_ids: nil, claude_asset_ids: nil)
    expect(page.waiting_house).to eq(%i[monkey claude])
  end

  describe "#over?" do
    it "is over once the last day's close is in" do
      player("Ann", 3)
      expect(page).not_to be_over
      seed_asset_values(spy, Contest.last_day(week.first, 1).then { [it] })
      expect(page).to be_over
    end

    it "is over at the start for a contest nobody joined" do
      expect(page).to be_over
    end
  end
end

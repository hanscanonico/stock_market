# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LeaderboardPage do
  def page_for(user)
    described_class.build(params: {}, viewer: user, ability: Ability.new(user))
  end

  it "keeps a paused agent on the board until its round ends" do
    trading, waiting, finishing, over = create_list(:arena_agent, 4, horizon: "week")
    [trading, finishing].each { |agent| create(:arena_round, agent: agent) }
    create(:arena_round, :settled, agent: over)
    [finishing, over].each(&:pause)

    expect(described_class.build(params: { horizon: "week" }).rows.pluck(:agent)).to contain_exactly(trading, waiting, finishing)
  end

  describe "#selected_horizon" do
    def open_round(horizon, started_on, **agent)
      create(:arena_round, agent: create(:arena_agent, horizon: horizon, **agent), started_on: started_on)
    end

    def opening_horizon(params = {}) = described_class.build(params: params).selected_horizon

    def finish_a_round(*horizons)
      horizons.each { |horizon| create(:arena_round, :settled, horizon: horizon, rank: 1, started_on: Date.new(2026, 1, 1)) }
    end

    it "opens on the round that has run longest, among the horizons with a finished one" do
      finish_a_round("week", "month", "two_weeks")
      open_round("week", Date.new(2026, 12, 21))
      open_round("month", Date.new(2026, 12, 1))
      open_round("two_weeks", Date.new(2026, 12, 14))
      open_round("year", Date.new(2026, 7, 9))

      expect(opening_horizon).to eq("month")
      expect(opening_horizon(horizon: "decade")).to eq("month")
      expect(opening_horizon(horizon: "week")).to eq("week")
    end

    it "opens on the longest of the rounds that began the same day" do
      finish_a_round("month", "year", "two_months")
      %w[month year two_months].each { |horizon| open_round(horizon, Date.new(2027, 1, 1)) }

      expect(opening_horizon).to eq("year")
    end

    it "leaves out the rounds that its boards don't show" do
      finish_a_round("week", "year", "two_weeks")
      open_round("week", Date.new(2026, 12, 21))
      open_round("year", Date.new(2026, 1, 1), active: false)
      create(:arena_round, agent: create(:arena_agent, :private_agent), started_on: Date.new(2026, 1, 1))

      expect(opening_horizon).to eq("week")
    end

    it "opens on the week before any round has finished" do
      open_round("month", Date.new(2026, 12, 1))

      expect(opening_horizon).to eq("week")
    end
  end

  describe "#show_my_agents?" do
    it "hides the link from guests" do
      expect(page_for(nil).show_my_agents?).to be(false)
    end

    it "shows the link to a free user whose one agent is running" do
      owner = create(:user)
      create(:arena_agent, :private_agent, user: owner)

      expect(page_for(owner).show_my_agents?).to be(true)
    end

    it "shows the link to a pro user" do
      expect(page_for(create(:user, :pro)).show_my_agents?).to be(true)
    end
  end

  describe "#can_create_agent?" do
    it "is false for a guest and for a free user whose one agent is running" do
      owner = create(:arena_agent, :private_agent, user: create(:user)).user

      expect(page_for(nil).can_create_agent?).to be(false)
      expect(page_for(owner).can_create_agent?).to be(false)
    end

    it "is true for a pro user" do
      expect(page_for(create(:user, :pro)).can_create_agent?).to be(true)
    end
  end

  describe "#rows" do
    it "ranks agents of the selected horizon by their return so far" do
      winner = create(:arena_agent, horizon: "week", name: "Winner")
      loser  = create(:arena_agent, horizon: "week", name: "Loser")
      create(:arena_agent, horizon: "month", name: "Monthly")

      up = create(:stock, symbol: "UP", currency: "USD")
      create(:stock_value, asset: up, date: Date.current, base_price: 110)
      down = create(:stock, symbol: "DOWN", currency: "USD")
      create(:stock_value, asset: down, date: Date.current, base_price: 90)

      win_round = create(:arena_round, agent: winner, cash_balance: 0, starting_cash: 100_000)
      create(:arena_position, round: win_round, asset: up, shares: 1000)    # 110_000 → +10%
      lose_round = create(:arena_round, agent: loser, cash_balance: 0, starting_cash: 100_000)
      create(:arena_position, round: lose_round, asset: down, shares: 1000) # 90_000 → -10%
      [win_round, lose_round].each { |round| value_round(round) }

      page = described_class.build(params: { horizon: "week" })

      expect(page.rows.pluck(:agent)).to eq([winner, loser])
      expect(page.rows.first[:rank]).to eq(1)
      expect(page.rows.first[:current_return]).to eq(10.0)
    end

    it "counts wins and averages settled returns per agent" do
      create(:stock_value, asset: create(:stock, symbol: "ANY"), date: Date.current)
      champion = create(:arena_agent, horizon: "week", name: "Champion")
      [[1, 8.0], [1, 4.0], [3, 0.0], [2, 6.0], [4, 2.0]].each do |rank, return_pct|
        create(:arena_round, :on_record, agent: champion, rank: rank, return_pct: return_pct)
      end

      row = described_class.build(params: { horizon: "week" }).rows.first

      expect(row).to include(wins: 2, avg_return: 4.0)
    end

    it "withholds the average return of an agent with fewer than five settled rounds" do
      create(:stock_value, asset: create(:stock, symbol: "ANY"), date: Date.current)
      rookie = create(:arena_agent, horizon: "week", name: "Rookie")
      [9.0, 7.0, 5.0, 3.0].each { |return_pct| create(:arena_round, :on_record, agent: rookie, rank: 1, return_pct: return_pct) }

      row = described_class.build(params: { horizon: "week" }).rows.first

      expect(row).to include(wins: 4, avg_return: nil)
    end

    it "counts the full rounds that beat the S&P 500", :aggregate_failures do
      agent = create(:arena_agent, horizon: "week")
      [[5.0, 2.0], [-1.0, -3.0], [1.0, 4.0], [6.0, nil]].each do |return_pct, benchmark_pct|
        create(:arena_round, :on_record, agent: agent, return_pct: return_pct, benchmark_return_pct: benchmark_pct)
      end
      create(:arena_round, :on_record, agent: agent, day: Date.new(2026, 11, 4), started_on: Date.new(2026, 11, 4), rank: 1)

      expect(described_class.build(params: { horizon: "week" }).rows.first)
        .to include(beaten_rounds: 2, settled_rounds: 3, wins: 0)
    end

    it "places the round under way against its monkeys, with a column once one is placed", :aggregate_failures do
      create(:stock_value, asset: create(:stock, symbol: "ANY"), date: Date.current)
      placed = create(:arena_agent, horizon: "week", name: "Placed")
      create(:arena_agent, horizon: "week", name: "Waiting")
      round = create(:arena_round, agent: placed, monkeys_beaten: 973)
      page = -> { described_class.build(params: { horizon: "week" }) }

      expect(page.call.rows.to_h { |row| [row[:agent].name, row[:monkeys]] })
        .to eq("Placed" => Arena::MonkeyPlace.new(beaten: 973), "Waiting" => nil)
      expect(page.call).to have_attributes(monkeys?: true, blank_columns: 2)

      round.update!(monkeys_beaten: nil)
      expect(page.call).to have_attributes(monkeys?: false, blank_columns: 1)
    end

    it "issues a constant number of queries regardless of agent count" do
      create(:stock_value, asset: create(:stock, symbol: "ANY"), date: Date.current)

      expect(queries_to_build_rows(2)).to eq(queries_to_build_rows(6))
    end
  end

  describe "#standings" do
    let(:today) { Date.new(2026, 12, 11) }

    def open_round(name, value:, started_on: today - 4)
      round = create(:arena_round, agent: create(:arena_agent, horizon: "week", name: name), started_on: started_on)
      create(:arena_snapshot, round: round, date: today, total_value: value)
    end

    def names(page)
      page.standings.map { |row| row == page.benchmark_row ? "S&P 500" : row[:agent].name }
    end

    before do
      spy = create(:etf, symbol: "SPY")
      { today - 4 => 500, today - 1 => 520, today => 510 }.each { |date, close| create(:stock_value, asset: spy, date: date, base_price: close) }
    end

    it "places the S&P 500 among the agents by its return since the board's round began" do
      open_round("Ahead", value: 103_000)
      open_round("Behind", value: 101_000)
      create(:arena_agent, horizon: "week", name: "Waiting")
      page = described_class.build(params: {})

      aggregate_failures do
        expect(names(page)).to eq(["Ahead", "S&P 500", "Behind", "Waiting"])
        expect(page.benchmark_row).to have_attributes(return_pct: 2.0, since: today - 4)
        expect(page.rows.pluck(:edge)).to eq([1.0, -1.0, nil])
        expect(page.rows.pluck(:rank)).to eq([1, 2, 3])
      end
    end

    it "places the S&P 500 above an agent level with it" do
      open_round("Ahead", value: 103_000)
      open_round("Level", value: 102_000)

      expect(names(described_class.build(params: {}))).to eq(["Ahead", "S&P 500", "Level"])
    end

    it "places the S&P 500 above an agent still waiting for its first turn" do
      open_round("Ahead", value: 103_000)
      create(:arena_agent, horizon: "week", name: "Waiting")

      expect(names(described_class.build(params: {}))).to eq(["Ahead", "S&P 500", "Waiting"])
    end

    it "ranks an agent that joined late by its gap to the S&P 500 since its own first day" do
      open_round("Early", value: 103_000)
      open_round("Late", value: 100_000, started_on: today - 1)
      page = described_class.build(params: {})

      aggregate_failures do
        expect(page.rows.to_h { |row| [row[:agent].name, row[:edge]] }).to eq("Early" => 1.0, "Late" => 1.9231)
        expect(names(page)).to eq(["Late", "Early", "S&P 500"])
        expect(page.rows.to_h { |row| [row[:agent].name, row[:joined_on]] }).to eq("Early" => nil, "Late" => today - 1)
      end
    end

    it "measures the S&P 500 up to the last turn, though its next close is already in", :aggregate_failures do
      open_round("Early", value: 103_000)
      create(:stock_value, asset: Asset.find_by_symbol("SPY"), date: today + 1, base_price: 600)
      page = described_class.build(params: {})

      expect(page.benchmark_row.return_pct).to eq(2.0)
      expect(page.rows.sole).to include(current_return: 3.0, edge: 1.0)
    end

    it "measures an agent that missed the last turn up to its own" do
      open_round("Early", value: 103_000)
      behind = create(:arena_round, agent: create(:arena_agent, horizon: "week", name: "Behind"), started_on: today - 4)
      create(:arena_snapshot, round: behind, date: today - 1, total_value: 103_000)

      expect(described_class.build(params: {}).rows.to_h { |row| [row[:agent].name, row[:edge]] })
        .to eq("Early" => 1.0, "Behind" => -1.0)
    end

    it "measures the S&P 500 from the close that an early round first traded at" do
      { 18 => 400, 19 => 500 }.each do |day, close|
        create(:stock_value, asset: Asset.find_by_symbol("SPY"), date: Date.new(2026, 11, day), base_price: close)
      end
      open_round("Early", value: 100_000, started_on: Date.new(2026, 11, 19))

      expect(described_class.build(params: {}).benchmark_row.return_pct).to eq(27.5)
    end

    context "without a price for the S&P 500" do
      it "lists the agents alone, with no edge" do
        Asset.find_by_symbol("SPY").asset_values.delete_all
        create(:stock_value, asset: create(:stock, symbol: "ANY"), date: today)
        open_round("Alone", value: 103_000)
        page = described_class.build(params: {})

        expect(page.standings).to eq(page.rows)
        expect(page.rows.first[:edge]).to be_nil
      end
    end
  end

  describe "#slippage_range_bps" do
    it "spans the fee schedule's slippage" do
      expect(described_class.build(params: {}).slippage_range_bps).to eq([5, 20])
    end
  end

  def queries_to_build_rows(agent_count)
    Arena::Agent.destroy_all
    agent_count.times do
      agent = create(:arena_agent, horizon: "week")
      round = create(:arena_round, agent: agent, starting_cash: 100_000)
      create(:arena_snapshot, round: round, date: Date.current, total_value: 110_000)
    end

    count_queries { described_class.build(params: { horizon: "week" }).rows }
  end
end

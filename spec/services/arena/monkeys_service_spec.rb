# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::MonkeysService do
  let(:monday) { Date.new(2026, 12, 7) }
  let(:moves_on) { 2 }
  let(:assets) { 6 }
  let(:fx) { Arena::Replay::FxRates.new(["USD"], ends_on: monday + 14) }
  let(:after_costs) { ((1.1 / 1.0005) - 1) * 100 }

  before do
    create_list(:stock, assets, created_at: monday - 30).each do |stock|
      seed_asset_values(stock, (-3..8).map { |day| monday + day }) do |date, _|
        { close: date >= monday + moves_on ? 110 : 100, volume: 1_000 }
      end
    end
  end

  def round_of(values, status: "open", agent: create(:arena_agent, horizon: "week"))
    round = create(:arena_round, agent: agent, started_on: monday, ends_on: monday + 6, status: status)
    values.each { |day, value| create(:arena_snapshot, round: round, date: monday + day, total_value: value) }
    round
  end

  def call = described_class.call(horizon: "week", started_on: monday, ends_on: monday + 6, fx_rates: fx)
  def line_on(band, day) = band.lines.fetch((monday + day).iso8601)

  it "sets every agent of the rounds against the same monkeys, on each day they were valued", :aggregate_failures do
    ahead = round_of({ 0 => 99_950, 2 => 120_000 })
    behind = round_of({ 0 => 99_950, 2 => 100_000 })

    band = call

    expect([ahead, behind].map { |round| round.reload.monkeys_beaten }).to eq([1000, 0])
    expect(band.lines.keys).to eq([monday, monday + 2].map(&:iso8601))
    expect(line_on(band, 2)).to all(be_within(1e-4).of(after_costs))
    expect(line_on(band, 0)).to all(be_within(1e-4).of(((1 / 1.0005) - 1) * 100))
    expect(band).not_to be_closed
  end

  it "places a round at its newest value, against the monkeys of that day" do
    late = round_of({ 0 => 99_950, 1 => 99_000 })
    round_of({ 0 => 99_950, 2 => 120_000 })

    call

    expect(late.reload.monkeys_beaten).to eq(0)
  end

  it "leaves out an asset added after the first day, with the history it came with" do
    seed_asset_values(create(:stock, created_at: monday + 1), (-3..8).map { |day| monday + day }) { { close: 900 } }
    round_of({ 0 => 99_950, 2 => 100_000 })

    expect(line_on(call, 2)).to all(be_within(1e-4).of(after_costs))
  end

  it "draws only from what the Arena could trade on the first day" do
    seed_asset_values(create(:stock), [monday + 1, monday + 2]) { |_, index| { close: [100, 900][index] } }
    round_of({ 0 => 99_950, 2 => 100_000 })

    expect(line_on(call, 2)).to all(be_within(1e-4).of(after_costs))
  end

  context "with fewer assets than places" do
    let(:assets) { Arena::Monkeys::PLACES - 1 }

    it "sets nothing" do
      round = round_of({ 0 => 99_950, 2 => 100_000 })

      expect(call).to be_nil
      expect(round.reload.monkeys_beaten).to be_nil
    end
  end

  context "with as many assets as places" do
    let(:assets) { Arena::Monkeys::PLACES }

    it "gives every monkey all of them" do
      round_of({ 0 => 99_950, 2 => 100_000 })

      expect(line_on(call, 2)).to all(be_within(1e-4).of(after_costs))
    end
  end

  it "keeps no band for rounds not valued yet" do
    round_of({})

    expect { expect(call).to be_nil }.not_to change(Arena::MonkeyBand, :count)
  end

  context "once every round has settled" do
    let!(:rounds) { [120_000, 100_000].map { |last| round_of({ 0 => 99_950, 7 => last }, status: "settled") } }

    it "sets their places without dating them as updated", :aggregate_failures do
      rounds.each { |round| round.update_columns(updated_at: monday + 7) }

      call

      expect(rounds.map { |round| round.reload.monkeys_beaten }).to eq([1000, 0])
      expect(rounds.map(&:updated_at)).to all(eq(monday + 7))
    end

    it "closes the band on the day they closed, and never changes it again", :aggregate_failures do
      band = call
      Assets::Value.where(date: monday + 7).update_all(close: 50)
      round_of({ 0 => 99_950, 7 => 60_000 }, status: "settled")

      expect(band).to have_attributes(closed_on: monday + 7)
      expect { call }.not_to(change { [band.reload.attributes, rounds.map { |round| round.reload.attributes }] })
      expect(described_class.due).to be_empty
    end

    it "closes it whatever a retired agent's unsettled round does" do
      round_of({ 0 => 99_950, 3 => 99_000 }, agent: create(:arena_agent, horizon: "week", active: false))

      expect(call).to be_closed
    end

    it "keeps it open while a round still runs" do
      round_of({ 0 => 99_950, 3 => 99_000 })

      expect(call).not_to be_closed
    end
  end

  context "with a round from before the runs carried the right date" do
    let(:monday) { Date.new(2026, 11, 9) }
    let(:moves_on) { 0 }

    it "buys and values at the closes of the session before each day, as the round did" do
      round_of({ 0 => 99_950, 1 => 100_000 })

      expect(line_on(call, 1)).to all(be_within(1e-4).of(after_costs))
    end
  end

  describe ".due" do
    it "lists the rounds of each horizon that start and end together, until their band has closed" do
      round_of({ 0 => 99_950 })
      closed = create(:arena_round, agent: create(:arena_agent, horizon: "month"), started_on: monday,
                                    ends_on: monday + 23, status: "settled")
      create(:arena_monkey_band, horizon: "month", started_on: monday, ends_on: closed.ends_on, closed_on: monday + 24)
      create(:arena_round, agent: create(:arena_agent, :private_agent), started_on: monday, ends_on: nil)

      expect(described_class.due).to eq([["week", monday, monday + 6]])
    end
  end
end

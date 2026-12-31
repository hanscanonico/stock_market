# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::FamousPatternsService do
  let(:index) { create(:index, symbol: "^GSPC") }
  let(:first) { Date.new(2019, 1, 1) }

  # Measured from 2020 to 2022, then since 2023, with 2019 for the 200-day average.
  before do
    stub_const("#{described_class}::FIRST_YEAR", 2020)
    stub_const("#{described_class}::FIRST_CLOSE", first)
  end

  def only(key, direction: 1, yearly: false)
    pattern = FamousPatterns::Pattern.new(key: key, year: 2022, direction: direction, source: "https://example.com",
                                          page: nil, yearly: yearly)
    stub_const("FamousPatterns::ALL", [pattern])
  end

  def sessions(to: Date.new(2024, 12, 31), skip: []) = (first..to).select(&:on_weekday?) - skip

  # Closes on +days+, moved each session by what the block gives, in percent. Stored closes are rounded.
  def seed(days)
    close = 100.0
    seed_asset_values(index, days) { |date, i| { close: close *= 1 + (yield(date, i) / 100.0) } }
  end

  def outcome = described_class.call(symbol: "^GSPC")&.outcomes&.first
  def count_in(days, years, &) = days.select { |date| years.cover?(date.year) }.count(&)
  def until_published(date, before, since) = date.year <= 2022 ? before : since
  def year_start?(days, session) = session.positive? && days[session].year != days[session - 1].year

  it "sets Mondays against the other days, from the first session of each period", :aggregate_failures do
    only(:mondays, direction: -1)
    days = sessions
    seed(days) { |date, _| date.monday? ? until_published(date, -1.0, -0.5) : 0.1 }

    expect(outcome.before.pattern.total).to eq(count_in(days, 2020..2022, &:monday?))
    expect(outcome.before.others.total).to eq(count_in(days, 2020..2022) { !it.monday? })
    expect(outcome.since.pattern.total).to eq(count_in(days, 2023..2024, &:monday?))
    expect(outcome.before.extra).to be_within(1e-3).of(-1.1)
    expect(outcome.since.extra).to be_within(1e-3).of(-0.6)
    expect(outcome).to have_attributes(share_left: 55, verdict: :weaker)
  end

  # The others hold the Mondays' falls, so only they spread.
  it "sets Fridays against the other days, each with its own spread", :aggregate_failures do
    only(:fridays)
    days = sessions
    seed(days) { |date, _| { 5 => 1.0, 1 => -1.0 }.fetch(date.wday, 0.0) }
    mondays, rest = days.select { (2020..2022).cover?(it.year) }.reject(&:friday?).partition(&:monday?).map(&:size)
    others = mondays + rest

    expect(outcome.before.extra).to be_within(1e-3).of(1.0 + (mondays.to_f / others))
    expect(outcome.before.spreads.first).to be_within(1e-3).of(0.0)
    expect(outcome.before.spreads.last).to be_within(1e-3).of(Math.sqrt(mondays * rest / (others * (others - 1.0))))
  end

  it "sets the last session of each month and the first three of the next against the others", :aggregate_failures do
    only(:month_turns)
    days = sessions
    turns = days.group_by(&:beginning_of_month).values.flat_map { |month| [*month.first(3), month.last] }
    seed(days) { |date, _| turns.include?(date) ? until_published(date, 1.0, 0.2) : 0.0 }

    expect(outcome.before).to have_attributes(extra: be_within(1e-3).of(1.0), pattern: have_attributes(total: 36 * 4))
    expect(outcome.since.extra).to be_within(1e-3).of(0.2)
    expect(outcome.verdict).to eq(:gone)
  end

  it "takes the day before a weekday without a session, and leaves out the newest one", :aggregate_failures do
    only(:holiday_eves)
    days = sessions(skip: [Date.new(2021, 11, 25), Date.new(2023, 12, 25)])
    seed(days) { |date, _| [Date.new(2021, 11, 24), Date.new(2023, 12, 22)].include?(date) ? 1.0 : 0.0 }

    expect(outcome.before.pattern.total).to eq(1)
    expect(outcome.before.extra).to be_within(1e-3).of(1.0)
    expect(outcome.since.pattern.total + outcome.since.others.total).to eq(count_in(days, 2023..2024) - 1)
    expect(outcome.since.extra).to be_within(1e-3).of(1.0)
  end

  it "takes the last five sessions of December and the first two of January, once December is over", :aggregate_failures do
    only(:santa_claus)
    rally = sessions.group_by(&:beginning_of_month).flat_map do |month, dates|
      { 12 => dates.last(5), 1 => dates.first(2) }.fetch(month.month, [])
    end
    days = sessions(to: Date.new(2024, 12, 20))
    seed(days) { |date, _| rally.include?(date) ? 0.5 : 0.0 }

    expect(outcome.before.pattern.total).to eq((3 * 2) + (3 * 5))
    expect(outcome.since.pattern.total).to eq((2 * 2) + 5)
    expect(outcome.since.others.total).to eq(count_in(days, 2023..2024) - 9 - count_in(days, 2024..2024) { it.month == 12 })
    expect(outcome.since.extra).to be_within(1e-3).of(0.5)
  end

  # Quarters keep the closes and their averages exact. Only the second jump follows a close above the average.
  it "takes the sessions after a close above the average of the last 200", :aggregate_failures do
    only(:above_average)
    jumps = [Date.new(2021, 3, 1), Date.new(2021, 3, 2), Date.new(2023, 3, 1), Date.new(2023, 3, 2)]
    seed(sessions) { |date, _| jumps.include?(date) ? 25.0 : 0.0 }

    expect([outcome.before.pattern.total, outcome.since.pattern.total]).to eq([200, 200])
    expect(outcome.before.pattern.average).to be_within(1e-3).of(25.0 / 200)
    expect(outcome.before.others.average).to be_positive
  end

  it "sets November to April against May to October", :aggregate_failures do
    only(:november_to_april)
    days = sessions
    seed(days) { |date, _| [11, 12, 1, 2, 3, 4].include?(date.month) ? until_published(date, 0.2, 0.1) : 0.0 }

    expect(outcome.before.pattern.total).to eq(count_in(days, 2020..2022) { [11, 12, 1, 2, 3, 4].include?(it.month) })
    expect(outcome).to have_attributes(share_left: 50, verdict: :weaker)
  end

  it "sets the years after a win of the NFC against the others, as Koppett counted them", :aggregate_failures do
    only(:super_bowl, yearly: true)
    nfc = SuperBowlWinners::ALL.select { it.first_conference == :nfc }.map(&:year)
    days = sessions(to: Date.new(2025, 12, 31))
    year_moves = days.each_index.select { year_start?(days, it) }.to_h { [days[it], nfc.include?(days[it].year) ? 10.0 : -5.0] }
    seed(days) { |date, _| year_moves.fetch(date, 0.0) }

    expect(outcome.before).to have_attributes(right: 3, total: 3, extra: be_within(1e-3).of(15.0))
    expect(outcome.since).to have_attributes(right: 3, rises: 1, total: 3)
    expect(outcome.verdict).to eq(:still_there)
  end

  it "sets the rest of the year after a January up against that after a January down", :aggregate_failures do
    only(:january_barometer, yearly: true)
    days = sessions(to: Date.new(2025, 12, 31))
    month_starts = days.group_by(&:beginning_of_month).values.map(&:first)
    seed(days) do |date, _|
      next 0.0 if month_starts.exclude?(date) || date == month_starts.find { it.year == 2025 }

      up, down = { 1 => [2.0, -2.0], 2 => until_published(date, [10.0, -5.0], [4.0, -2.0]) }.fetch(date.month, [0.0, 0.0])
      date.year.even? ? up : down
    end

    expect(outcome.before).to have_attributes(right: 3, total: 3, extra: be_within(1e-3).of(15.0))
    expect(outcome.since).to have_attributes(right: 2, total: 2, extra: be_within(1e-3).of(6.0))
  end

  it "follows each new close", :aggregate_failures do
    only(:november_to_april)
    seed(sessions) { |date, _| date.month == 11 ? 1.0 : 0.0 }
    before = outcome.since

    seed_asset_values(index, [Date.new(2025, 1, 6)]) { { close: index.asset_values.order(:date).last.close * 0.5 } }
    index.update!(last_synced_at: 1.minute.from_now)

    expect(outcome.since.pattern.total).to eq(before.pattern.total + 1)
    expect(outcome.since.pattern.average).to be_negative
    expect(described_class.call(symbol: "^GSPC").last_date).to eq(Date.new(2025, 1, 6))
  end

  it "waits for the index and for both sides of each pattern", :aggregate_failures do
    expect(described_class.call(symbol: "^GSPC")).to be_nil

    only(:holiday_eves)
    seed(sessions(skip: [Date.new(2021, 11, 25)])) { 0.0 }
    expect(outcome).to be_nil
  end
end

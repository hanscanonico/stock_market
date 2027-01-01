# frozen_string_literal: true

require "rails_helper"

# The first week of 2027, one evening at a time: LATE and LATEDOG close a session behind, NEVER has no price yet,
# and SPY's close of January 6 comes only the next day.
RSpec.describe "The stock picks race's first week" do
  include ActiveSupport::Testing::TimeHelpers

  let(:sessions) { %w[2027-01-04 2027-01-05 2027-01-06 2027-01-07 2027-01-08] }
  let(:helpers) { ApplicationController.helpers }

  def list(key, symbols)
    StockPicksRaces::List.new(key: key, publisher: key.capitalize, author: nil, chosen_by: nil,
                              published_on: Date.new(2026, 12, 10), year: 2027, url: "https://example.com/#{key}",
                              reprinted_on: nil, paywalled: false, read_at: [], assumed: [], of_two: [],
                              weights: symbols.index_with(1.to_d))
  end

  before do
    lists = [list("first", %w[A B]), list("second", %w[C LATE]), list("third", %w[D NEVER])]
    stub_const("StockPicksRaces::LISTS", lists.index_by(&:key))
    stub_const("StockPicksRaces::RACES", { 2027 => lists })
    stub_const("StockPicksRaces::SP500", { "members" => %w[A B C D], "changes" => [] })
    stub_const("StockPicksRaces::RaceService::SECTOR_FUNDS", [])
    stub_const("StockPicksRaces::RaceService::MEMBERS", 2)
    stub_const("StockPicksRaces::Draws::SIZE", 2)
    stub_dogs_lists({ 2027 => { members: %w[A C LATEDOG D], yields: { "LATEDOG" => 4.0, "A" => 3.0 } } }, size: 2)
    create(:stock, symbol: "NEVER", name: "Never Co.")
    create(:stock, symbol: "LATEDOG", name: "Late Dog Inc.")
    (%w[A B C D LATE LATEDOG] + %w[SPY AGG]).each do |symbol|
      seed_dog(symbol, { "2025-12-31" => 90, "2026-12-31" => 100 }, factory: %w[SPY AGG].include?(symbol) ? :etf : :stock)
    end
  end

  # The closes that come in on the evening of +day+: the i-th session of 2027 closes at 101 + i.
  def evening(day)
    travel_to(Time.utc(*day.split("-").map(&:to_i), 23))
    i = sessions.index(day)
    bar = ->(at) { { sessions[at] => 101 + at } }
    %w[A B C D AGG].each { seed_dog(it, bar[i]) }
    %w[LATE LATEDOG].each { seed_dog(it, bar[i - 1]) if i.positive? }
    seed_dog("SPY", bar[i - 1]) if day == "2027-01-07"
    seed_dog("SPY", bar[i]) unless day == "2027-01-06"
    StockPicksRaces::ShowPage.build(year: 2027)
  end

  def line(page, key) = page.lines.find { it.key == key }
  def late(page, key) = line(page, key).late.map { [it.symbol, it.late_on.to_s] }

  it "ranks every list it can from the first session, and names what each one waits for", :aggregate_failures do
    page = evening("2027-01-04")
    expect(page).to have_attributes(begun?: true, as_of: Date.new(2027, 1, 4), finished?: false)
    expect(line(page, "first").change.round(2)).to eq(1.0)
    expect(late(page, "second")).to eq([%w[LATE 2026-12-31]])
    expect(line(page, "second").change.round(2)).to eq(0.5)
    expect(line(page, "third")).to have_attributes(change: nil, waiting: [have_attributes(symbol: "NEVER")])
    expect(late(page, "dogs")).to eq([%w[LATEDOG 2026-12-31]])
    expect(page.ranking.last.line.key).to eq("third")

    page = evening("2027-01-05")
    expect([page.as_of, late(page, "second")]).to eq([Date.new(2027, 1, 5), [%w[LATE 2027-01-04]]])

    page = evening("2027-01-06")
    expect([page.as_of, late(page, "second")]).to eq([Date.new(2027, 1, 5), []])

    evening("2027-01-07")
    page = evening("2027-01-08")
    expect(page).to have_attributes(as_of: Date.new(2027, 1, 8), finished?: false)
    expect(late(page, "second")).to eq([%w[LATE 2027-01-07]])
    expect(late(page, "dogs")).to eq([%w[LATEDOG 2027-01-07]])
    expect(helpers.race_late_note(line(page, "third"), page)).to include("Waiting for a first close: Never Co.")
    expect(helpers.race_late_note(line(page, "dogs"), page)).to include("Counted at their last close: Late Dog Inc. (Jan 7, 2027).")
  end
end

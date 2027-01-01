# frozen_string_literal: true

require "rails_helper"

RSpec.describe WarsAndAttacks::IndexPage do
  def page = described_class.build
  def keys(cases) = cases.map { it.event.key }

  def seed_closes(from, to, shut: [])
    asset = create(:index, symbol: "^GSPC")
    seed_asset_values(asset, (from..to).select(&:on_weekday?) - shut.to_a) { |_date, i| { close: 100 + i } }
  end

  it "names the cases before 1952 whose Saturday session came before the news, and those after closed days", :aggregate_failures do
    shut = [*Date.new(1941, 12, 15)..Date.new(1941, 12, 19), Date.new(1942, 1, 5), Date.new(1942, 1, 19), Date.new(1942, 1, 20)]
    seed_closes(Date.new(1941, 11, 3), Date.new(1942, 1, 30), shut: shut)
    stub_war_list(sunday: { news: Date.new(1941, 12, 7) }, saturday_after_close: { news: Date.new(1941, 11, 15), after_close: true },
                  saturday: { news: Date.new(1941, 11, 22) }, friday_after_close: { news: Date.new(1941, 11, 28), after_close: true },
                  shut: { news: Date.new(1941, 12, 12), after_close: true },
                  long_weekend: { news: Date.new(1942, 1, 2), after_close: true },
                  two_days_shut: { news: Date.new(1942, 1, 16), after_close: true })

    expect(keys(page.before_lost_saturdays)).to eq(%w[saturday_after_close sunday])
    expect(keys(page.after_closed_days)).to eq(%w[shut two_days_shut])
  end

  it "stops naming lost Saturday sessions in June 1952" do
    seed_closes(Date.new(1952, 5, 1), Date.new(1952, 7, 31))
    stub_war_list(may: { news: Date.new(1952, 5, 18) }, june: { news: Date.new(1952, 6, 8) })

    expect(keys(page.before_lost_saturdays)).to eq(%w[may])
  end

  it "counts the cases that began less than a year after the one before, and those under way", :aggregate_failures do
    seed_closes(Date.new(2020, 1, 6), Date.new(2021, 12, 31))
    stub_war_list(first: { news: Date.new(2020, 2, 4) }, a_year_after: { news: Date.new(2021, 2, 4) },
                  within: { news: Date.new(2021, 6, 1) })
    start = (Date.new(2020, 1, 6)..Date.new(2021, 5, 31)).count(&:on_weekday?) + 99
    sessions = (Date.new(2021, 6, 1)..Date.new(2021, 12, 31)).count(&:on_weekday?)

    expect(page.overlapping).to eq(1)
    expect([page.year, page.latest_sessions]).to eq([252, sessions])
    expect(page.latest_change).to be_within(0.0001).of(sessions.to_f / start)
    expect(keys(page.under_way)).to eq(%w[a_year_after within])
    expect(keys(page.newest_first)).to eq(%w[within a_year_after first])
    expect([keys(page.earlier), page.row(:month).sessions]).to eq([%w[first a_year_after], 21])
    expect(page.listed_changes(page.latest).size).to eq(4)
  end
end

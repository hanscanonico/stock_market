# frozen_string_literal: true

# Fed decisions in place of FedMeetings' from the S&P 500 seeded by seed_fed_market: a rise, then a cut, a rise decided
# on a Saturday, a hold, a cut and the latest rise, whose closes fall. Returns the dates of the closes.
module FedTurnsStub
  SESSIONS = 700
  LATEST = 650

  def seed_fed_market
    dates = seed_sp500(Date.new(2020, 1, 6), *Array.new(SESSIONS) { 1000 + (2 * (it <= LATEST ? it : (2 * LATEST) - it)) })
    saturday = dates[200..].find(&:friday?) + 1
    rates = [[dates[10], 1.5], [dates[50], 1.25], [saturday, 1.5], [dates[300], 1.5], [dates[400], 1.0],
             [dates[LATEST], 1.25]]
    stub_fed_decisions(rates)
    dates
  end

  def stub_fed_decisions(rates)
    by_year = rates.group_by { |date, _| date.year }
                   .transform_values { |days| days.to_h { |date, rate| [date.strftime("%m-%d"), rate] } }
    stub_const("FedMeetings::EARLIER", [])
    stub_const("FedMeetings::ALL", RateDecision.list(by_year, before: 1.0))
  end
end

RSpec.configure do |config|
  config.include FedTurnsStub
end

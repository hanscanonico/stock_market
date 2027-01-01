# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketHolidaysHelper do
  def page(far_out)
    chance = MarketEvents::Chance.new(1.0, 0.5, Array.new(1000) { it < far_out ? 2.0 : 0.0 })
    instance_double(MarketHolidays::IndexPage, chance: chance, split_year: 1990, late: EventOutcome.of([1.0] * 324))
  end

  it "says how often luck alone gives the lead, from the share of the random groups", :aggregate_failures do
    expect(helper.market_holidays_chance(page(76))).to start_with(
      "Since 1990, luck alone gives a lead that large about one time in 13: groups of 324 sessions"
    )
    expect(helper.market_holidays_chance(page(250))).to include("about one time in 4:")
    I18n.with_locale(:fr) do
      expect(helper.market_holidays_chance(page(76))).to include("environ une fois sur 13\u00a0:")
    end
  end

  it "calls rare a lead that no random group matches" do
    expect(helper.market_holidays_chance(page(0))).to include("under 1% of the time: rare")
  end
end

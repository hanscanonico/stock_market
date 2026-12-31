# frozen_string_literal: true

require "rails_helper"

RSpec.describe FamousPatternsHelper do
  def era(average, right: 0, others: 0.0, spreads: [1.0, 1.0])
    FamousPatterns::Era.new(pattern: ChangeSummary.new(total: 40, rise_share: right * 100.0 / 40, average: average),
                            others: ChangeSummary.new(total: 13, rise_share: 100.0, average: others), spreads: spreads)
  end

  def outcome(key, before, since)
    FamousPatterns::Outcome.new(pattern: FamousPatterns::ALL.find { it.key == key }, before: before, since: since)
  end

  it "says a verdict is close to a limit, in both languages", :aggregate_failures do
    santa = outcome(:santa_claus, era(1.0), era(0.7516))

    expect(helper.famous_pattern_verdict_note(santa)).to eq("Weaker, near a limit")
    expect(helper.famous_pattern_near(santa)).to eq("That is within 3 points of the 75% limit, so the verdict may change with the coming closes.")
    expect(helper.famous_pattern_lines([santa])).to end_with("1972. That is close to a limit, so it may change with the coming closes.")
    I18n.with_locale(:fr) { expect(helper.famous_pattern_near(santa)).to include("à 3 points ou moins du seuil de 75") }
    expect(helper.famous_pattern_near(outcome(:santa_claus, era(1.0), era(0.6)))).to be_nil
  end

  it "sets a yearly rule against always saying up", :aggregate_failures do
    january = outcome(:january_barometer, era(14.0), era(8.6, right: 27))

    expect(helper.famous_pattern_against_up(january))
      .to eq("Since 1973, it was right 27 years of 53: fewer than always saying “up”, right 40.")
    expect(helper.famous_pattern_against_up(outcome(:mondays, era(-1.0), era(-0.5)))).to be_nil
  end
end

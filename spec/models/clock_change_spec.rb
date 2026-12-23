# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClockChange do
  def changes(city, years) = described_class.in(city, years).map { |change| [change.date.iso8601, change.season] }

  it "follows the rules of each city, which changed over the years", :aggregate_failures do
    expect(changes(:new_york, 2006..2007)).to eq([["2006-04-02", :spring], ["2006-10-29", :fall], ["2007-03-11", :spring], ["2007-11-04", :fall]])
    expect(changes(:paris, 1995..1996)).to eq([["1995-03-26", :spring], ["1995-09-24", :fall], ["1996-03-31", :spring], ["1996-10-27", :fall]])
  end
end

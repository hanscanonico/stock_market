# frozen_string_literal: true

require "rails_helper"

RSpec.describe Presidencies do
  it "follows one president with the next, without a gap", :aggregate_failures do
    [described_class::UNITED_STATES, described_class::FRANCE].each do |list|
      expect(list.each_cons(2).map { |before, _| before.to }).to eq(list.drop(1).map(&:from))
      expect(list).to all(have_attributes(name: be_present, from: be < list.last.to))
    end
  end
end

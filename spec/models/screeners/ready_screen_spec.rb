# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::ReadyScreen do
  it "has valid criteria for every screen" do
    expect(described_class::ALL.map(&:criteria)).to all(be_valid)
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ReadyAlert do
  described_class::ALL.each do |key, settings|
    it "has settings that make an alert, for #{key}" do
      expect(build(:indicator_alert, threshold: nil, **settings)).to be_valid
    end
  end
end

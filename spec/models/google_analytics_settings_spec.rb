# frozen_string_literal: true

require "rails_helper"

RSpec.describe GoogleAnalyticsSettings do
  it "counts the visits of production alone", :aggregate_failures do
    expect(described_class.measurement_id).to be_nil

    allow(Rails.env).to receive(:production?).and_return(true)
    expect(described_class.measurement_id).to start_with("G-")
  end
end

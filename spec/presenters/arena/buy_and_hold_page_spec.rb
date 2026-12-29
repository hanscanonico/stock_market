# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::BuyAndHoldPage do
  it "says in a word how often the strategies did better" do
    verdicts = [0, 24, 25, 49, 50, 100].map do |won|
      described_class.new(instance_double(ActiveRecord::Relation, pick: [100, 10, won])).verdict
    end

    expect(verdicts).to eq(%i[rarely rarely sometimes sometimes often often])
  end
end

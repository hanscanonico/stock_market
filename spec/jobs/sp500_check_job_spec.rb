# frozen_string_literal: true

require "rails_helper"
require "fugit"

RSpec.describe Sp500CheckJob do
  include ActiveSupport::Testing::TimeHelpers

  let(:newest) { Sp500.newest_change.date }
  let(:messages) { [] }

  before do
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message) { |message, **| messages << message }
  end

  def alerts_on(day)
    messages.clear
    travel_to(day)
    described_class.perform_now
    messages
  end

  it "stays quiet for four months after the newest change" do
    expect(alerts_on(newest + 4.months - 1.day)).to be_empty
  end

  it "asks for S&P's changes once the newest is four months old" do
    expect(alerts_on(newest + 4.months))
      .to eq(["Sp500CheckJob: the S&P 500's members have no change since #{newest}: add those S&P has announced"])
  end

  it "runs every day" do
    schedule = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml")).deep_symbolize_keys
    cron = Fugit::Cron.parse(schedule.fetch(:production).values.find { it[:class] == described_class.name }[:schedule])

    expect((Date.new(2027, 1, 1)..Date.new(2027, 12, 31)).count { cron.match?(Time.utc(it.year, it.month, it.day, 6, 40)) })
      .to eq(365)
  end
end

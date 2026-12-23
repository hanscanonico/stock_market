# frozen_string_literal: true

require "rails_helper"
require "open3"

RSpec.describe "spec/clock_at.rb" do
  def run_from_january_first(script)
    environment = { "CLOCK_AT" => "2027-01-01", "TZ" => "America/New_York" }
    output, = Open3.capture2e(environment, RbConfig.ruby, "-r", "bundler/setup", "-r", "./spec/clock_at.rb", "-e", script)
    output.lines(chomp: true)
  end

  it "moves Time.now, Date.today and DateTime.now to CLOCK_AT, a date that starts in UTC" do
    output = run_from_january_first(<<~RUBY)
      puts Time.now.utc.strftime("%F %H"), Time.now(in: "UTC").strftime("%F %H"), Date.today, DateTime.now.strftime("%F %H")
    RUBY

    expect(output).to eq(["2027-01-01 00", "2027-01-01 00", "2026-12-31", "2026-12-31 19"])
  end

  it "keeps the clock ticking" do
    expect(run_from_january_first("start = Time.now; sleep 0.01; puts Time.now > start")).to eq(["true"])
  end

  it "lets travel_to set another date, and comes back to CLOCK_AT after it" do
    output = run_from_january_first(<<~RUBY)
      require "active_support/all"
      require "active_support/testing/time_helpers"
      include ActiveSupport::Testing::TimeHelpers
      travel_to(Time.utc(2030, 5, 5, 12)) { puts Time.now.utc.to_date, Date.today, DateTime.now.to_date }
      puts Time.now.utc.to_date
    RUBY

    expect(output).to eq(%w[2030-05-05 2030-05-05 2030-05-05 2027-01-01])
  end
end

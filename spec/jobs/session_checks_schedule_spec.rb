# frozen_string_literal: true

require "rails_helper"
require "fugit"

RSpec.describe "The checks at current prices" do
  let(:tasks) { YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)["production"] }

  it "run every five minutes without sharing one, since their requests count towards the same limit", :aggregate_failures do
    checks = %w[check_price_alerts check_watchlist_moves check_session_alerts refresh_main_markets]
    minutes = checks.map { |task| Fugit::Cron.parse(tasks.dig(task, "schedule")).minutes }

    expect(minutes.map(&:size)).to all(eq(12))
    expect(minutes.flatten.uniq.size).to eq(48)
  end
end

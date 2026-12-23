# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pages of a year that has begun without a session" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.utc(2027, 1, 2, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2027, 1, 1, 4))
    create(:stock, symbol: "KO", current_price: 80, current_price_date: Date.new(2026, 12, 31))
  end

  # Browsers remember a permanent redirect, and would never open the page once it exists.
  it "lead to their section, for now only", :aggregate_failures do
    pages = %w[/markets /best-performing-stocks /cac-40-stocks /largest-etfs].product(%w[2027 2027/01 2027/q1])
    (pages << ["/biggest-stock-moves", "2027"]).each do |section, period|
      get "#{section}/#{period}"

      expect(response).to have_http_status(:found).and redirect_to(section)
    end
  end
end

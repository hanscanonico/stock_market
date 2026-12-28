# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Names of the buttons of My alerts" do
  let(:user) { create(:user, :pro) }
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", current_price: 150) }

  before do
    driven_by(:rack_test)
    login_as(user, scope: :user)
  end

  # Rows of the same words can't be told apart by those who go from button to button.
  it "say which alert each one acts on", :aggregate_failures do
    create(:indicator_alert, user: user, asset: stock, threshold: 70)
    create(:indicator_alert, :inactive, user: user, asset: stock, comparator: "crosses_below", threshold: 30)
    create(:price_alert, user: user, asset: stock, price: 200)
    visit indicator_alerts_path

    names = all(".alert-actions .btn").map { |button| button.text.squish }
    expect(names).to include("Pause, AAPL, rises to $200.00", "Pause, AAPL, RSI (14) crosses above 70", "Resume, AAPL, RSI (14) crosses below 30")
    expect(names.uniq.size).to eq(9)
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::KeptYears" do
  let(:owner) { create(:user) }
  let(:kept) { create(:arena_backtest, :own_rules, user: owner, ends_on: Date.new(2022, 3, 28), starts_on: Date.new(2015, 1, 2), kept_until: Date.new(2025, 3, 28)) }

  before { sign_in owner }

  it "opens the run already made on them rather than make another", :aggregate_failures do
    shown = create(:arena_backtest, :own_rules, user: owner, kept_for: kept, starts_on: Date.new(2022, 3, 29), ends_on: Date.new(2025, 3, 28))

    expect { post arena_backtest_kept_years_path(kept) }.not_to change(Arena::Backtest, :count)
    expect(response).to redirect_to(arena_backtest_path(shown))
  end

  it "says why it can't run them now" do
    post arena_backtest_kept_years_path(kept)

    expect(response).to redirect_to(arena_backtest_path(kept, anchor: "kept"))
    expect(flash[:alert]).to eq("This strategy's assets never have enough history to hold 5 positions. Pick fewer holdings.")
  end

  it "finds no years kept by a test of someone else's" do
    post arena_backtest_kept_years_path(create(:arena_backtest, :own_rules, starts_on: Date.new(2015, 1, 2), ends_on: Date.new(2022, 3, 28),
                                                                            kept_until: Date.new(2025, 3, 28)))

    expect(response).to have_http_status(:not_found)
  end

  it "finds none kept by a test that kept none" do
    post arena_backtest_kept_years_path(create(:arena_backtest, :own_rules, user: owner))

    expect(response).to have_http_status(:not_found)
  end
end

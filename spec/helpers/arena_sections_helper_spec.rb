# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaSectionsHelper do
  let(:strategy_pages) do
    %w[asset_strategies backtest_rounds backtests best_strategies buy_and_holds examples indicator_settings
       last_years_bests market_falls portfolios rotations signals since_the_books skill_or_luck stop_losses strategy_pairs
       take_profits trading_costs win_rates]
  end
  # They redirect, or answer with data or a part of a page.
  let(:without_a_header) { %w[assets claude_emails claude_purchases feeds follows live_standings study_files tested_ideas] }

  it "puts every page of the Arena among those on agents or those on strategies" do
    controllers = Rails.application.routes.routes.select { |route| route.verb == "GET" }
                       .filter_map { |route| route.defaults[:controller] }.uniq.grep(/\Aarena/)

    expect(controllers - described_class::AGENT_PAGES)
      .to match_array((strategy_pages + without_a_header).map { |name| "arena/#{name}" })
  end
end

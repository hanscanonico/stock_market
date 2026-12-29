# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaExamplesHelper do
  before { helper.extend(ArenaNumbersHelper) }

  def said(held:, since:)
    stance = Arena::Stance.new(held: held, since: since)
    [helper.arena_stance(stance), helper.arena_last_trade(stance), helper.arena_stance_sentence(stance, on: Date.new(2025, 4, 30))]
  end

  it "gives the day the strategy bought what it holds" do
    expect(said(held: true, since: Date.new(2025, 4, 1)))
      .to eq(["holding since Apr 1, 2025", "bought on Apr 1, 2025",
              "At the close of Apr 30, 2025, this strategy was invested, after buying on Apr 1, 2025."])
  end

  it "gives the day it went back to cash" do
    expect(said(held: false, since: Date.new(2025, 4, 1)))
      .to eq(["in cash since Apr 1, 2025", "sold on Apr 1, 2025",
              "At the close of Apr 30, 2025, this strategy was in cash, after selling on Apr 1, 2025."])
  end

  it "gives no date before the first trade" do
    expect(said(held: false, since: nil))
      .to eq(["in cash, no trade yet", "no trade yet", "At the close of Apr 30, 2025, this strategy was in cash and had not traded yet."])
  end

  it "gives a win rate from five closed trades on, and the plain count before", :aggregate_failures do
    helper.extend(ArenaClaudeHelper)
    few, enough = [[4, 3], [1200, 900]].map do |closed, won|
      Arena::TradeRecord.new(closed_trades_count: closed, winning_trades_count: won, average_win_pct: 1,
                             average_loss_pct: -1, days_invested_pct: nil)
    end

    expect(helper.arena_trades_won(few)).to eq(["3 of 4", "each a purchase and its sale, too few for a rate"])
    expect(helper.arena_trades_won(enough)).to eq(["75%", "900 of 1,200, each a purchase and its sale"])
  end
end

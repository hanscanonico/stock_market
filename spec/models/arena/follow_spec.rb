# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Follow do
  let(:user) { create(:user) }

  def store(key = "golden_cross", symbol = "SPY", **)
    create(:arena_backtest, :example, example_key: key, example_symbol: symbol, data_through: "2025-04-28", **)
  end

  # The day's renewal, with its new trade.
  def trade(test, day, side)
    test.update!(data_through: day)
    test.rounds.first.update!(trades: [*test.rounds.first.trades, { "executed_on" => day, "side" => side }])
  end

  it "starts from the position the test's page shows", :aggregate_failures do
    store(sides: { "2025-04-01" => "buy" })
    store("breakout")

    expect(create(:arena_follow, user: user)).to be_held
    expect(create(:arena_follow, user: create(:user), example_key: "breakout")).not_to be_held
  end

  it "needs a stored test to start from", :aggregate_failures do
    follow = build(:arena_follow, user: user)

    expect(follow).not_to be_valid
    expect(follow.errors.attribute_names).to eq([:seen_through])
  end

  it "covers one strategy on the free plan and any number on Pro", :aggregate_failures do
    store
    store("breakout")
    create(:arena_follow, user: user)
    second = build(:arena_follow, user: user, example_key: "breakout")

    expect(second).not_to be_valid
    expect(second.errors.full_messages.to_sentence).to start_with("The free plan covers 1 strategy at a time.")
    user.update!(plan: :pro)
    expect(second).to be_valid
  end

  it "leaves a strategy the code no longer has out of the free plan's count" do
    store
    store("breakout")
    create(:arena_follow, user: user).update_columns(example_key: "retired")

    expect(build(:arena_follow, user: user, example_key: "breakout")).to be_valid
  end

  it "claims each change of position once", :aggregate_failures do
    test = store(sides: { "2025-04-01" => "buy" })
    follow = create(:arena_follow, user: user)
    expect(follow.claim_news!).to be_nil

    trade(test, "2025-04-30", "sell")
    expect(follow.claim_news!).to eq(:moved)
    expect(follow.reload).not_to be_held
    expect(follow.news).to eq("“Golden cross” sold the S&P 500 (SPY)")
    expect(follow.claim_news!).to be_nil
  end

  context "with a sale announced before the close" do
    let!(:test) { store(sides: { "2025-04-01" => "buy" }) }
    let(:follow) { create(:arena_follow, user: user) }

    before { follow.announced!(Date.new(2025, 4, 29)) }

    it "announces a close once, and the next one only after the news of the first", :aggregate_failures do
      expect(follow).not_to be_unannounced(Date.new(2025, 4, 29), after: Date.new(2025, 4, 28))
      expect(follow).not_to be_unannounced(Date.new(2025, 4, 30), after: Date.new(2025, 4, 29))

      trade(test, "2025-04-29", "sell")
      follow.claim_news!
      expect(follow).to be_unannounced(Date.new(2025, 4, 30), after: Date.new(2025, 4, 29))
    end

    it "doesn't tell again a trade made at that close", :aggregate_failures do
      trade(test, "2025-04-29", "sell")

      expect(follow.claim_news!).to be_nil
      expect(follow.reload).not_to be_held
    end

    it "tells once that the test didn't trade, after it ran on that close", :aggregate_failures do
      expect(follow.claim_news!).to be_nil
      test.update!(data_through: "2025-04-29")

      expect(follow.claim_news!).to eq(:called_off)
      expect(follow.cancellation).to eq("“Golden cross” didn't trade the S&P 500 (SPY) after all")
      expect(follow.claim_news!).to be_nil
    end

    it "tells a trade made at a later close" do
      trade(test, "2025-04-30", "sell")

      expect(follow.claim_news!).to eq(:moved)
    end
  end

  it "says nothing of a strategy that sold and bought back in between" do
    test = store(sides: { "2025-04-01" => "buy" })
    follow = create(:arena_follow, user: user)
    trade(test, "2025-04-29", "sell")
    trade(test, "2025-04-30", "buy")

    expect(follow.claim_news!).to be_nil
  end

  it "notes an old position that a renewal changed, without calling it news", :aggregate_failures do
    test = store(sides: { "2025-04-01" => "buy" })
    follow = create(:arena_follow, user: user)
    test.rounds.first.update!(trades: [{ "executed_on" => "2025-04-10", "side" => "sell" }])

    expect(follow.claim_news!).to be_nil
    expect(follow.reload).not_to be_held
  end

  it "doesn't call news a trade that a renewal moved onto the last day seen", :aggregate_failures do
    test = store(sides: { "2025-04-01" => "buy" })
    follow = create(:arena_follow, user: user)
    trade(test, "2025-04-28", "sell")
    test.update!(data_through: "2025-04-29")

    expect(follow.claim_news!).to be_nil
    expect(follow.reload).to have_attributes(held: false, seen_through: Date.new(2025, 4, 29))
  end

  it "tells that an announced first purchase didn't happen" do
    test = store
    follow = create(:arena_follow, user: user)
    follow.announced!(Date.new(2025, 4, 29))
    test.update!(data_through: "2025-04-29")

    expect(follow.claim_news!).to eq(:called_off)
  end

  it "waits while the test has no result, and skips a strategy the code no longer has", :aggregate_failures do
    test = store(sides: { "2025-04-01" => "buy" })
    follow = create(:arena_follow, user: user)
    test.update_columns(status: "failed")
    expect(follow.claim_news!).to be_nil

    follow.update_columns(example_key: "retired")
    expect(follow.claim_news!).to be_nil
    expect(user.arena_follows.current).to be_empty
  end
end

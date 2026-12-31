# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaTradingHelpedHelper do
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus") }
  let(:sonnet) { create(:arena_agent, strategy_key: "claude_sonnet") }

  def summary(rounds) = helper.arena_trading_helped_summary(Arena::TradingHelped.build(rounds: rounds))

  it "gives a loss as points taken off, smallest first, with the middle round and the rounds that make most of it" do
    rounds = play_rounds(opus, [[-3, 0], [-1, 0], [-2, 0], [-1, 0], [-4, 0]], model: "claude-opus-5-5")

    expect(summary(rounds)).to eq(
      "So far the models did worse by trading after their first day than they would have by leaving their first " \
      "purchases alone. That is likely, not proven: redrawing the 5 starting days at random, the later trades took " \
      "1.4 to 3.0 points off the average round in 9 draws out of 10. In the middle round, they changed its return by " \
      "-2.00 pts. 2 of the 5 rounds make more than half of the gap. Rounds that share days rise and fall together, " \
      "which is why the starting days are redrawn rather than the rounds."
    )
  end

  it "gives a gain as points added" do
    rounds = play_rounds(opus, [[3, 0], [1, 0], [2, 0], [1, 0], [4, 0]], model: "claude-opus-5-5")

    expect(summary(rounds)).to start_with("So far the models did better").and include("added 1.4 to 3.0 points")
  end

  it "keeps the signs of a range on both sides of zero" do
    rounds = play_rounds(opus, [[-3, 0], [2, 0], [-1, 0], [3, 0], [-2, 0], [0.5, 0]], model: "claude-opus-5-5")

    expect(summary(rounds)).to include("by anything from -1.5 pts to +1.3 pts in 9 draws out of 10")
  end

  it "leaves out the sentence on the largest rounds once the gaps cancel out" do
    rounds = play_rounds(opus, [[1, 0], [-1, 0], [2, 0], [-2, 0], [0.5, 0], [-0.5, 0]], model: "claude-opus-5-5")

    expect(summary(rounds)).not_to include("more than half")
  end

  it "names the versions left out of the verdict" do
    rounds = play_rounds(opus, [[-1, 0]] * 5, model: "claude-opus-5-5") +
             play_rounds(sonnet, [[1, 0]], model: "claude-sonnet-5-6")

    expect(summary(rounds)).to end_with("Claude Sonnet 5.6 is left out of this: too few rounds yet, and a newer model " \
                                        "may trade differently.")
  end
end

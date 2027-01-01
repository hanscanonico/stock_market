# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaTradingHelpedHelper do
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus") }
  let(:sonnet) { create(:arena_agent, strategy_key: "claude_sonnet") }

  def summary(rounds) = helper.arena_trading_helped_summary(Arena::TradingHelped.build(rounds: rounds))

  it "gives a cost as points taken off, smallest first, and says which rounds count" do
    rounds = play_rounds(opus, [[-3, 0], [-1, 0], [-2, 0], [-1, 0], [-4, 0], [-2, 0]], model: "claude-opus-5-5")

    expect(summary(rounds)).to eq(
      "So far, trading after the first day cost the models 2.2 points a round on average, against keeping their " \
      "first purchases. That is likely, not proven: it holds with any one of the 6 starting days left out, and " \
      "redrawing those days at random gives a cost of 1.5 to 3.0 points in 9 draws out of 10. Only rounds played " \
      "from their first day count here: 6 with trades after it, begun on 6 different days."
    )
  end

  it "gives a gain as points added" do
    rounds = play_rounds(opus, [[3, 0], [1, 0], [2, 0], [1, 0], [4, 0], [2, 0]], model: "claude-opus-5-5")

    expect(summary(rounds)).to include("added 2.2 points a round").and include("gives 1.5 to 3.0 points more")
  end

  context "in French" do
    it "puts point in the singular under 2" do
      rounds = play_rounds(opus, [[-2, 0], [-1, 0], [-2, 0], [-1, 0], [-2, 0], [-1.5, 0]], model: "claude-opus-5-5")

      expect(I18n.with_locale(:fr) { summary(rounds) }).to include("coûté aux modèles 1,6\u00A0point par manche")
        .and include("de 1,3 à 1,8\u00A0point dans")
    end

    it "puts points in the plural from 2" do
      rounds = play_rounds(opus, [[-3, 0], [-1, 0], [-2, 0], [-1, 0], [-4, 0], [-2, 0]], model: "claude-opus-5-5")

      expect(I18n.with_locale(:fr) { summary(rounds) }).to include("2,2\u00A0points par manche")
        .and include("de 1,5 à 3,0\u00A0points dans")
    end
  end

  context "with a cost that turns on a few starting days" do
    it "says it can't be told yet, with the average cost" do
      rounds = play_rounds(opus, ([[-1, 0]] * 4) + [[-6, 0], [1, 0]], model: "claude-opus-5-5")

      expect(summary(rounds)).to start_with(
        "It can't be told yet whether trading after the first day helped. So far the later trades cost 1.5 points a " \
        "round on average, but a few starting days make the difference."
      )
    end
  end

  context "with an unclear gain" do
    it "gives it as points added" do
      rounds = play_rounds(opus, [[3, 0], [-2, 0], [1, 0], [-3, 0], [2, 0], [-0.5, 0]], model: "claude-opus-5-5")

      expect(summary(rounds)).to include("So far the later trades added 0.1 points a round on average")
    end
  end

  context "with gaps that cancel out" do
    it "says the later trades changed little" do
      rounds = play_rounds(opus, [[1, 0], [-1, 0], [2, 0], [-2, 0], [0.5, 0], [-0.5, 0]], model: "claude-opus-5-5")

      expect(summary(rounds)).to include("changed the average round by less than 0.1 points")
    end
  end

  it "names the versions left out of the verdict" do
    rounds = play_rounds(opus, [[-1, 0]] * 5, model: "claude-opus-5-5") +
             play_rounds(sonnet, [[1, 0]], model: "claude-sonnet-5-6")

    expect(summary(rounds)).to end_with("Claude Sonnet 5.6 is left out of this: too few rounds yet, and a newer model " \
                                        "may trade differently.")
  end
end

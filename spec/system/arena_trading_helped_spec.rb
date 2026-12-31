# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Did trading help Claude?" do
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus", name: "Claude Opus", horizon: "week") }
  let(:haiku) { create(:arena_agent, strategy_key: "claude_haiku", name: "Claude Haiku", horizon: "week") }

  def table = all("#trading-helped-table tbody tr").map { |row| row.text.squish }

  context "with enough rounds" do
    before do
      play_rounds(opus, [[-1, 1], [2, 1], [-3, 0], [-1, 0], [-2, 1], [1, 1]], model: "claude-opus-5-5")
      play_rounds(haiku, [[-2, 0], [-1, 1], [-4, -1], [0, 1], [-3, 0], [-1, 1]], model: "claude-haiku-5-5")
    end

    it "sets each model's rounds against their first purchases, and says how sure that is", :aggregate_failures do
      visit "/alpha-arena/claude"

      within("#trading-helped") do
        expect(page).to have_css("h2", text: "Did trading help?")
        expect(table).to eq(["Haiku 5.5 6 of 6 -1.83% +0.33% 0 of 6", "Opus 5.5 5 of 6 -1.00% +0.60% 1 of 5",
                             "Together 11 of 12 -1.45% +0.45% 1 of 11"])
        expect(find_by_id("trading-helped-summary").text).to match(
          /\ASo far the models did worse by trading after their first day than they would have by leaving their first purchases alone\. That is likely, not proven: redrawing the 6 starting days at random, the later trades took \d\.\d to \d\.\d points off the average round in 9 draws out of 10\. In the middle round, they changed its return by -2\.00 pts\. \d of the 11 rounds make more than half of the gap\. Rounds that share days rise and fall together/
        )
      end
    end

    it "speaks French" do
      visit "/fr/alpha-arena/claude"

      within("#trading-helped") do
        expect(table.last).to eq("Ensemble 11 sur 12 -1,45 % +0,45 % 1 sur 11")
        expect(page).to have_text("Jusqu'ici, les modèles ont fait moins bien en passant des ordres après leur premier jour")
      end
    end
  end

  context "with a newer version still short of rounds" do
    before do
      play_rounds(opus, [[-1, 1], [2, 1], [-3, 0], [-1, 0], [-2, 1]], model: "claude-opus-5-5")
      create(:arena_agent, strategy_key: "claude_sonnet", name: "Claude Sonnet", horizon: "week").then do |sonnet|
        play_rounds(sonnet, [[1, 0]], model: "claude-sonnet-5-6")
      end
    end

    it "shows it apart and leaves it out of the verdict", :aggregate_failures do
      visit "/alpha-arena/claude"

      within("#trading-helped") do
        expect(table).to eq(["Sonnet 5.6 1 of 1 Too early to tell", "Opus 5.5 5 of 5 -1.00% +0.60% 1 of 5"])
        expect(page).to have_text("Claude Sonnet 5.6 is left out of this: too few rounds yet")
      end
    end
  end

  context "with too few rounds" do
    before { play_rounds(opus, [[-1, 1], [2, 1]], model: "claude-opus-5-5") }

    it "says it is too early to tell, and gives no verdict" do
      visit "/fr/alpha-arena/claude"

      expect(find_by_id("trading-helped-summary").text).to eq(
        "Trop tôt pour le dire : 2 manches terminées ont des ordres après leur premier jour pour l'instant, " \
        "et il en faut 5 pour juger."
      )
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — what decided a finished round" do
  let(:ends_on) { Date.new(2026, 12, 20) }

  def entrant(name, rank, purchases)
    result = purchases.sum { |_, made| made }
    round = create(:arena_round, :settled, agent: create(:arena_agent, name: name), started_on: ends_on - 6,
                                           ends_on: ends_on, rank: rank, final_value: 100_000 + result,
                                           return_pct: result / 1_000.0, benchmark_return_pct: 1, fees_paid: 314)
    purchases.each do |asset, made|
      create(:arena_trade, round: round, asset: asset, side: "buy", cash_delta: -20_000, fee: 20)
      create(:arena_position, round: round, asset: asset, settled_usd_value: 20_000 + made)
    end
    create(:arena_snapshot, round: round, date: ends_on + 1)
  end

  before do
    fortinet = create(:stock, symbol: "FTNT", name: "Fortinet")
    entrant("Claude Sonnet", 1, [[fortinet, 9_514], [create(:stock, symbol: "CRWD", name: "CrowdStrike"), -1_932]])
    entrant("Claude Opus", 2, [[fortinet, 9_514], [create(:stock, symbol: "GNRC", name: "Generac"), -2_185],
                               [create(:stock, symbol: "PANW", name: "Palo Alto Networks"), -1_001]])
    entrant("Claude Haiku", 3, [[create(:stock, symbol: "NET", name: "Cloudflare"), 1_548],
                                [create(:stock, symbol: "ZS", name: "Zscaler"), -2_257]])
  end

  it "says which purchase decided the round, and each agent's best and worst", :aggregate_failures do
    visit "/alpha-arena/results/week/2026-12-20"

    expect(page).to have_text("One purchase decided this round: Claude Sonnet gained $9,514 on Fortinet, more than its " \
                              "whole gain. Without it, its return would have been -1.93%. It was also the best purchase " \
                              "of Claude Opus. The round's costliest purchase: Claude Haiku lost $2,257 on Zscaler.")
    within("#what-decided") do
      expect(all("tbody tr").map(&:text)).to match(
        [/Claude Sonnet\s+Fortinet\s+\+\$9,514\s+CrowdStrike\s+-\$1,932\s+-1\.93%\s+-0\.31%/,
         /Claude Opus\s+Fortinet\s+\+\$9,514\s+Generac\s+-\$2,185\s+-3\.19%/,
         /Claude Haiku\s+Cloudflare\s+\+\$1,548\s+Zscaler\s+-\$2,257\s+-2\.26%/]
      )
    end
  end

  it "says it in French" do
    visit "/fr/alpha-arena/results/week/2026-12-20"

    expect(page).to have_text(/Un seul achat a décidé de cette manche[[:space:]]:[[:space:]]Claude Sonnet a gagné 9[[:space:]]514[[:space:]]\$ sur Fortinet, plus que tout son gain\. Sans cet achat, son rendement aurait été de -1,93[[:space:]]%\./)
    within("#what-decided") { expect(page).to have_css("th", text: "Meilleur achat") }
  end

  context "with an agent whose holdings have no settled value" do
    before do
      round = Arena::Round.joins(:agent).find_by!(arena_agents: { name: "Claude Haiku" })
      round.positions.first.update!(settled_usd_value: nil)
    end

    it "names it under the table, in English and in French", :aggregate_failures do
      visit "/alpha-arena/results/week/2026-12-20"
      expect(page).to have_text("Claude Haiku is left out of this table: what it still held at the close could not be valued.")
      expect(page).to have_css("#what-decided tbody tr", count: 2)

      visit "/fr/alpha-arena/results/week/2026-12-20"
      expect(page).to have_text(/Claude Haiku n'apparaît pas dans ce tableau[[:space:]]: ce qu'il détenait encore/)
    end
  end

  context "with a winner whose holdings have no settled value" do
    before { Arena::Round.joins(:agent).find_by!(arena_agents: { name: "Claude Sonnet" }).positions.update_all(settled_usd_value: nil) }

    it "says what decided the round is not shown, rather than nothing" do
      visit "/alpha-arena/results/week/2026-12-20"

      expect(page).to have_text("What decided this round is not shown: what Claude Sonnet still held at the close could " \
                                "not be valued.")
    end
  end

  context "with a winner that made no trade" do
    before do
      sonnet = Arena::Round.joins(:agent).find_by!(arena_agents: { name: "Claude Sonnet" })
      sonnet.positions.delete_all
      sonnet.trades.delete_all
    end

    it "says it came first without a trade" do
      visit "/fr/alpha-arena/results/week/2026-12-20"

      expect(page).to have_text("Claude Sonnet finit premier sans avoir passé un seul ordre.")
    end
  end
end

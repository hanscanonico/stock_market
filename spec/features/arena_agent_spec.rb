# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena agent detail page", type: :feature do
  let!(:agent) { create(:arena_agent, name: "Momentum Rider", slug: "momentum-rider", horizon: "week") }
  let!(:stock) { create(:stock, symbol: "FEAT", name: "Feature Corp", currency: "USD") }

  before do
    create(:stock_value, asset: stock, date: Date.current, base_price: 150)
    round = create(:arena_round, agent: agent, cash_balance: 10_000, starting_cash: 100_000)
    create(:arena_position, round: round, asset: stock, shares: 10, entry_price: 100)
  end

  it "shows the agent name, round metadata, and open positions" do
    visit alpha_arena_agent_path("momentum-rider")

    expect(page).to have_content("Momentum Rider")
    expect(page).to have_content("FEAT")
    expect(page).to have_content("Feature Corp")
    expect(page).to have_content(I18n.t("arena.agent.quantity"))
    expect(page).to have_content(I18n.t("arena.agent.fees"))
    expect(page).to have_css("td.font-mono", text: "10")
  end

  it "links back to the leaderboard" do
    visit alpha_arena_agent_path("momentum-rider")
    click_link I18n.t("arena.agent.back")
    expect(page).to have_current_path(alpha_arena_path)
  end

  context "with an unknown slug" do
    it "redirects to the leaderboard" do
      visit alpha_arena_agent_path("no-such-agent")
      expect(page).to have_current_path(alpha_arena_path)
    end
  end

  context "with an agent that has no open round" do
    let!(:idle_agent) { create(:arena_agent, name: "Idle Bot", slug: "idle-bot", horizon: "week") }

    it "shows the empty state message" do
      visit alpha_arena_agent_path("idle-bot")
      expect(page).to have_content(I18n.t("arena.empty"))
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena agent detail page" do
  let!(:agent) { create(:arena_agent, name: "Momentum Rider", slug: "momentum-rider", horizon: "week") }
  let!(:stock) { create(:stock, symbol: "FEAT", name: "Feature Corp", currency: "USD") }

  before do
    create(:stock_value, asset: stock, date: Date.current, base_price: 150)
    round = create(:arena_round, agent: agent, cash_balance: 10_000, starting_cash: 100_000)
    create(:arena_position, round: round, asset: stock, shares: 10, entry_price: 100)
    value_round(round)
  end

  it "shows the agent name, round metadata, and open positions" do
    visit alpha_arena_agent_path("momentum-rider")

    expect(page).to have_text("Momentum Rider")
    expect(page).to have_text("FEAT")
    expect(page).to have_text("Feature Corp")
    expect(page).to have_text(I18n.t("arena.agent.quantity"))
    expect(page).to have_text(I18n.t("arena.agent.fees"))
    expect(page).to have_css("td.font-mono", text: "10")
  end

  context "with a holding whose stock has split two for one since" do
    it "shows the shares it holds now, and says why they aren't those of the purchase" do
      bought_on = Date.current - 3
      stock = create(:stock, symbol: "SPLT", currency: "USD")
      create(:stock_value, asset: stock, date: bought_on, base_price: 100)
      create(:stock_value, asset: stock, date: bought_on + 1, base_price: 110)
      create(:arena_position, round: agent.current_round, asset: stock, shares: 7, entry_price: 200,
                              entry_date: bought_on, entry_priced_on: bought_on)
      note = "Quantities and purchase prices are adjusted for splits"

      visit alpha_arena_agent_path("momentum-rider")

      expect(find("tr", text: "SPLT")).to have_text("14").and have_text("$100.00")
      expect(page).to have_text(note)

      stock.asset_values.update_all("close = close * 2")
      visit alpha_arena_agent_path("momentum-rider")
      expect(find("tr", text: "SPLT")).to have_text("$200.00")
      expect(page).to have_no_text(note)
    end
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

    it "says that it starts at the next daily run" do
      visit alpha_arena_agent_path("idle-bot")
      expect(page).to have_text("It starts at the next daily run.")
    end
  end
end

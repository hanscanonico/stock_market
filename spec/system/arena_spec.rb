# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena", type: :system do
  before { driven_by(:rack_test) }

  it "shows the Alpha Arena link in the navbar" do
    visit root_path

    expect(page).to have_link("Alpha Arena", href: alpha_arena_path)
  end

  it "lists competing agents on the public leaderboard" do
    agent = create(:arena_agent, horizon: "day", name: "Mean Reverter (Day)")
    stock = create(:stock, symbol: "AAA", currency: "USD")
    create(:stock_value, asset: stock, date: Date.current, base_price: 100)
    round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
    create(:arena_position, round: round, asset: stock, shares: 1000)

    visit alpha_arena_path

    expect(page).to have_content("Alpha Arena")
    expect(page).to have_content("Mean Reverter (Day)")
  end

  it "switches horizon via the tabs" do
    create(:arena_agent, horizon: "day", name: "Day Agent")

    visit alpha_arena_path
    click_link "1 Week"

    expect(page).to have_content(I18n.t("arena.empty"))
    expect(page).to have_no_content("Day Agent")
  end

  it "swaps the leaderboard frame without a full reload", :js do
    create(:arena_agent, horizon: "day", name: "Day Agent")

    visit alpha_arena_path
    expect(page).to have_content("Day Agent")
    click_link "1 Week"

    expect(page).to have_content(I18n.t("arena.empty"))
  end
end

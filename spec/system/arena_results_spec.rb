# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — finished rounds" do
  let(:ends_on) { Date.new(2026, 12, 20) }
  let(:winner) { create(:arena_agent, name: "Dog Catcher", slug: "dog-catcher") }

  before do
    settle(winner, rank: 1, return_pct: 8.37)
    settle(create(:arena_agent, name: "Crypto Degen"), rank: 2, return_pct: -3, started_on: ends_on - 2)
    create(:arena_round, :settled, agent: winner, horizon: "week", ends_on: ends_on - 7, rank: 1)
  end

  def settle(agent, **attributes)
    round = create(:arena_round, :settled, agent: agent, horizon: "week", started_on: ends_on - 6, ends_on: ends_on,
                                           benchmark_return_pct: 5.22, **attributes)
    create(:arena_snapshot, round: round, date: ends_on + 1)
  end

  it "leads from the leaderboard to a round's final standings", :aggregate_failures do
    visit alpha_arena_path
    expect(page).to have_text("Last finished round, Dec 14 to Dec 21, 2026: Dog Catcher came first with +8.37%, " \
                              "against +5.22% for the S&P 500.")

    click_link "See the standings"

    expect(page).to have_current_path("/alpha-arena/results/week/2026-12-20")
    expect(page).to have_css("h1", text: "Dec 14 to Dec 21, 2026")
    expect(page).to have_text("The S&P 500 made +5.22% over the same days, and 1 of the 2 agents beat it.")
    expect(all("tbody tr").map(&:text)).to match([/1 Dog Catcher \+8\.37% \+5\.22% \+3\.15 pts/,
                                                  /2 Crypto Degen\s+Joined on Dec 18, 2026/])
  end

  it "lists the finished rounds of a horizon, or the day the first one ends", :aggregate_failures do
    create(:arena_round, horizon: "year", ends_on: Date.new(2026, 12, 31))

    visit arena_results_path
    expect(first("tbody tr")).to have_text(/Dec 14 to Dec 21, 2026 Dog Catcher \+8\.37% \+5\.22% 1 of 2/)

    click_link "1 Year"
    expect(page).to have_text("The first one ends on Dec 31, 2026.")

    click_link "2 Months"
    expect(page).to have_text("No round of this length has finished yet.")
  end

  it "moves between rounds, and opens from an agent's round history", :aggregate_failures do
    visit alpha_arena_agent_path(winner)
    within("#track-record") { click_link "Dec 14, 2026" }

    click_link "← Previous round"
    expect(page).to have_current_path("/alpha-arena/results/week/2026-12-13")

    click_link "Next round →"
    expect(page).to have_current_path("/alpha-arena/results/week/2026-12-20")
    expect(page).to have_no_link("Next round →")
  end

  it "reads naturally in French", :aggregate_failures do
    visit arena_result_path("week", "2026-12-20", locale: :fr)

    expect(page).to have_css("h1", text: "Du 14 décembre au 21 décembre 2026")
    expect(page).to have_title("1 semaine : du 14 décembre au 21 décembre 2026", exact: false)
    expect(page).to have_text("et 1 agent sur 2 l'a battu.")
  end

  it "names a retired agent without a link to its page", :aggregate_failures do
    winner.update!(active: false)

    visit arena_result_path("week", "2026-12-20")

    expect(page).to have_text("Dog Catcher")
    expect(page).to have_no_link("Dog Catcher")
  end
end

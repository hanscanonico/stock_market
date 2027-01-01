# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — finished rounds" do
  let(:ends_on) { Date.new(2026, 12, 20) }
  let(:winner) { create(:arena_agent, name: "Dog Catcher", slug: "dog-catcher") }

  before do
    settle(winner, rank: 1, return_pct: 8.37)
    settle(create(:arena_agent, name: "Crypto Degen"), rank: 2, return_pct: -3, started_on: ends_on - 2)
    create(:arena_round, :settled, agent: winner, horizon: "week", started_on: ends_on - 13, ends_on: ends_on - 7, rank: 1)
  end

  def settle(agent, ends: ends_on, **attributes)
    round = create(:arena_round, :settled, agent: agent, horizon: "week", started_on: ends - 6, ends_on: ends,
                                           benchmark_return_pct: 5.22, **attributes)
    create(:arena_snapshot, round: round, date: ends + 1)
  end

  it "leads from the leaderboard to a round's final standings", :aggregate_failures do
    visit alpha_arena_path
    expect(page).to have_text("Last finished round (1 week), Dec 14 to Dec 21, 2026: Dog Catcher came first with +8.37%, " \
                              "against +5.22% for the S&P 500.")

    click_link "See the standings"

    expect(page).to have_current_path("/alpha-arena/results/week/2026-12-20")
    expect(page).to have_css("h1", text: "Dec 14 to Dec 21, 2026")
    expect(page).to have_text("against +5.22% for the S&P 500. 1 of 2 agents beat the S&P 500.")
    expect(page).to have_no_text("provisional")
    expect(all("tbody tr").map(&:text)).to match([/1 Dog Catcher \+8\.37% \+5\.22% \+3\.15 pts/,
                                                  /2 Crypto Degen\s+Joined on Dec 18, 2026/])
  end

  it "answers how often the strategies beat the S&P 500, from the Arena's front page", :aggregate_failures do
    gold = create(:arena_agent, name: "Gold Bug", slug: "gold-bug", strategy_key: "goldbug")
    (2..6).each do |week|
      settle(winner, ends: ends_on - (7 * week), rank: 1, return_pct: 6)
      settle(gold, ends: ends_on - (7 * week), rank: 2, return_pct: 5)
    end
    month = create(:arena_round, :on_record, agent: create(:arena_agent, horizon: "month"), rank: 1)
    create(:arena_snapshot, round: month, date: month.ends_on)
    visit alpha_arena_path
    expect(page).to have_css("h1 + p", text: "So far, only one of the 2 strategies has beaten it in more than half of its one-week rounds.")

    click_link "Each strategy's record"

    expect(page).to have_text("Since Nov 2, 2026, 6 rounds of this length have finished. Over those rounds, the strategies " \
                              "beat the S&P 500 55% of the time. Only one of the 2 beat it in more than half")
    expect(all("#record tbody tr").map(&:text)).to match([/Momentum Rider/, /Gold Bug 0 of 5 -0\.22 pts 0/])
    expect(page).to have_css("h2", text: "Every finished round, newest first")

    click_link "1 month"

    expect(page).to have_css("h2", text: "Every finished round, newest first")
    expect(page).to have_no_css("#record")
  end

  it "draws how a round went, day by day", :js do
    round = Arena::Round.find_by!(ends_on: ends_on, rank: 1)
    (0..6).each { |day| create(:arena_snapshot, round: round, date: ends_on - day) }

    visit "/alpha-arena/results/week/2026-12-20"

    expect(page).to have_css(".arena-panel", text: /How the round went.*for the winner and the agent that picks at random/m)
    expect(page).to have_css(".arena-chart canvas[aria-label='How the round went'][style*='height']")
  end

  it "says so on every page of a round that an outage interrupted", :aggregate_failures do
    year = create(:arena_agent, horizon: "year", name: "Year Agent", slug: "year-agent")
    settled = create(:arena_round, :settled, agent: year, started_on: Date.new(2025, 1, 1), ends_on: Date.new(2025, 12, 31), rank: 1)
    running = create(:arena_round, agent: year, started_on: Date.new(2026, 1, 1), ends_on: Date.new(2026, 12, 31))
    [settled, running].product(%w[07-11 07-12 09-07 09-08]).each do |round, day|
      create(:arena_snapshot, round: round, date: Date.parse("#{round.started_on.year}-#{day}"))
    end
    late = create(:arena_round, agent: create(:arena_agent, horizon: "year"), started_on: Date.new(2026, 10, 28))
    create(:arena_snapshot, round: late, date: Date.new(2026, 10, 28))

    visit arena_results_path(horizon: "year")
    expect(page).to have_css("tbody tr", text: "Paused for 56 days by an outage")

    visit "/alpha-arena/results/year/2025-12-31"
    expect(page).to have_text("The Arena was down from Jul 13, 2025 to Sep 6, 2025: no agent could trade")

    visit alpha_arena_path(horizon: "year")
    expect(page).to have_text(/The Arena was down from Jul 13, 2026 to Sep 6, 2026: no agent could trade.*Who is ahead in the round/m)

    click_link "Year Agent"
    expect(page).to have_css(".arena-panel", text: "The Arena was down from")

    visit alpha_arena_path(horizon: "week")
    expect(page).to have_no_text("The Arena was down")
  end

  it "lists the finished rounds of a horizon, or the day the first one ends", :aggregate_failures do
    first_end = 9.days.from_now.to_date
    create(:arena_round, horizon: "year", ends_on: first_end)
    create(:arena_round, horizon: "year", ends_on: 2.days.ago)
    create(:arena_round, agent: create(:arena_agent, active: false), horizon: "year", ends_on: first_end - 1)

    visit arena_results_path
    expect(first("tbody tr")).to have_text(/Dec 14 to Dec 21, 2026 Dog Catcher \+8\.37% \+5\.22% 1 of 2/)

    click_link "1 year"
    expect(page).to have_text("The first one ends on #{I18n.l(first_end, format: :session)}.")

    click_link "2 months"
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

  it "says that a round began late, in the list and on its page", :aggregate_failures do
    create(:arena_round, :settled, agent: create(:arena_agent, horizon: "three_weeks"), rank: 1, benchmark_return_pct: 0,
                                   started_on: Date.new(2026, 12, 5), ends_on: Date.new(2026, 12, 6))
    visit arena_results_path(horizon: "three_weeks")
    expect(first("tbody tr")).to have_text("Began late: it was due on Nov 16, 2026")

    click_link "Dec 5 to Dec 6, 2026"
    expect(page).to have_text("This round began on Dec 5, 2026 instead of Nov 16, 2026.")

    visit arena_result_path("week", "2026-12-20")
    expect(find("main")).to have_no_text("instead of")
  end

  it "reads naturally in French", :aggregate_failures do
    visit arena_result_path("week", "2026-12-20", locale: :fr)

    expect(page).to have_css("h1", text: "Du 14 décembre au 21 décembre 2026")
    expect(page).to have_title("1 semaine : du 14 décembre au 21 décembre 2026", exact: false)
    expect(page).to have_text("1 agent sur 2 a battu le S&P 500.")
  end

  it "gives a late winner's first day and its S&P 500 since then", :aggregate_failures do
    settle(create(:arena_agent, name: "Latecomer"), ends: ends_on + 11, rank: 1, started_on: ends_on + 10,
                                                    return_pct: 4, benchmark_return_pct: 2)
    settle(winner, ends: ends_on + 11, rank: 2, started_on: ends_on - 100, return_pct: 6, benchmark_return_pct: 12)

    visit arena_result_path("week", ends_on + 11, locale: :fr)
    expect(page).to have_css("h1", text: "Du 11 septembre 2026 au 1er janvier 2027")
    expect(page).to have_text("Latecomer, arrivé le 30 décembre 2026, a fini en tête avec +4,00 %, " \
                              "contre +2,00 % pour le S&P 500 depuis ce jour-là.")

    visit arena_results_path
    expect(first("tbody tr")).to have_text(/Latecomer\s+Joined on Dec 30, 2026\s+\+4\.00% \+12\.00% 1 of 2/)
  end

  it "keeps the sentence right for a lone agent, with or without a benchmark", :aggregate_failures do
    lone = settle(winner, ends: ends_on + 7, rank: 1, return_pct: 4, benchmark_return_pct: 6).round

    visit arena_result_path("week", ends_on + 7)
    expect(page).to have_text("against +6.00% for the S&P 500.")
    expect(page).to have_no_text("agents beat")

    lone.update!(benchmark_return_pct: nil)
    visit current_path
    expect(page).to have_css(".page-lead", text: "Dog Catcher came first with +4.00%.", exact_text: true)
  end

  it "doesn't link a settled round that has no rank yet, and marks standings that can still change", :aggregate_failures do
    create(:arena_round, :settled, agent: winner, horizon: "week", started_on: Date.new(2026, 11, 2), ends_on: ends_on - 42)
    create(:arena_round, horizon: "week", ends_on: ends_on)

    visit alpha_arena_agent_path(winner)
    within("#track-record") { expect(page).to have_text("Nov 2, 2026").and have_no_link("Nov 2, 2026") }

    visit arena_result_path("week", "2026-12-20")
    expect(page).to have_text("These standings are provisional")
  end

  it "says which closes the first rounds traded at, on their pages alone", :aggregate_failures do
    [22, 29].each { |day| settle(winner, ends: Date.new(2026, 11, day), rank: 1, return_pct: 4) }

    visit arena_result_path("week", "2026-11-22")
    expect(page).to have_text("Before Nov 23, 2026, most assets were traded and valued at the close of the session before")
    visit arena_result_path("week", "2026-11-29")
    expect(page).to have_no_text("the session before")
  end

  it "names a retired agent without a link to its page", :aggregate_failures do
    winner.update!(active: false)

    visit arena_result_path("week", "2026-12-20")

    expect(page).to have_text("Dog Catcher")
    expect(page).to have_no_link("Dog Catcher")
  end
end

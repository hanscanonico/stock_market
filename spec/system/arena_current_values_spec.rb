# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The Arena at current prices", :js do
  include_context "with live quotes"
  include_context "with a board under way"

  before { driven_by(:selenium_chrome_headless) }

  def order = page.all("#live_arena tbody tr").map { |row| row.text[/Bold|Steady|S&P 500/] }

  it "draws the leaderboard again in its new order, and keeps the reader's place in it", :aggregate_failures do
    visit alpha_arena_path
    expect(page).to have_css("#live_arena td", text: "+4.00%")
    expect(order).to eq(["Steady", "S&P 500", "Bold"])
    page.execute_script("document.querySelector('#live_arena a[href$=\"/bold\"]').focus()")

    publish_board
    expect(page).to have_css("#live_arena td", text: "+20.00%").and have_text("Prices of Dec 23")
    expect(order).to eq(["Bold", "S&P 500", "Steady"])
    expect(page.evaluate_script("document.activeElement.textContent")).to eq("Bold")
  end

  it "leaves open the notes on how its figures are worked out", :aggregate_failures do
    visit alpha_arena_path
    expect(page).to have_no_text("Returns are net of trading costs.")
    find("summary", text: "How the figures are worked out").click

    publish_board
    expect(page).to have_css("#live_arena td", text: "+20.00%").and have_text("Returns are net of trading costs.")
  end

  it "follows another length of round once it is chosen", :aggregate_failures do
    create(:arena_round, agent: create(:arena_agent, horizon: "month", name: "Monthly"), started_on: monday, ends_on: monday + 9)
      .then { |round| value_round(round, on: tuesday) }
    visit alpha_arena_path
    click_link "1 month"
    expect(page).to have_css("#live_arena[data-live-quotes-url-value$='horizon=month']").and have_text("Monthly")

    publish_board
    expect(page).to have_text("Prices of Dec 23").and have_text("Monthly")
  end

  it "moves an agent's figures and holdings together", :aggregate_failures do
    visit alpha_arena_agent_path("bold")
    expect(page).to have_css(".arena-stat-value", text: "+1.00%")

    publish_board
    expect(page).to have_css(".arena-stat-value", text: "+20.00%").and have_css("#live_agent_positions td", text: "$20,000.00")
  end

  it "colours the price of a holding that has just moved", :aggregate_failures, :motion do
    publish_board
    visit alpha_arena_agent_path("bold")
    page.execute_script("Element.prototype.animate = function (frames) { window.tint = [this.dataset.priceOf, frames[0].color] }")

    travel 1.minute
    publish_board(bold: 119)
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

    expect(page).to have_css("#live_agent_positions [data-price]", text: "$119.00")
    expect(page.evaluate_script("window.tint")).to eq(["BOLD", "var(--negative)"])
  end

  it "moves what Claude holds, and sorts it again", :aggregate_failures do
    claude = create(:arena_agent, strategy_key: "claude_opus", horizon: "week", name: "Claude Opus")
    round = create(:arena_round, agent: claude, started_on: monday, ends_on: monday + 6)
    [bold_stock, steady_stock].each { |asset| create(:arena_position, round: round, asset: asset, entry_date: monday) }
    create(:arena_snapshot, round: round, date: tuesday)
    visit "/alpha-arena/stock-picks"
    expect(page).to have_css("#live_picks tbody tr:first-child", text: "STDY").and have_css("#live_picks td", text: "+4.00%")

    publish_board
    expect(page).to have_css("#live_picks tbody tr:first-child", text: "BOLD").and have_css("#live_picks td", text: "+20.00%")
  end
end

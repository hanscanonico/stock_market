# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A list far down a page", :js do
  include UnderTheNavbar

  let(:agent) { create(:arena_agent, strategy_key: "claude_opus", horizon: "year", slug: "far-down") }

  before do
    round = create(:arena_round, agent: agent)
    stock = create(:stock, symbol: "NVDA")
    30.times { |n| create(:arena_trade, round: round, asset: stock, executed_on: Date.current - n) }
    12.times { |n| create(:arena_decision, agent: agent, as_of: Date.current - n) }
    accept_cookie_consent
  end

  def space_above(section) = space_under_the_bar("document.querySelector('#{section} h2')")

  it "is reached by a link with its title in sight" do
    visit alpha_arena_agent_path(agent.slug, anchor: "transactions")

    expect(space_above("#transactions")).to be_between(0, 60)
  end

  it "comes back to its title at each page and each size", :aggregate_failures do
    visit alpha_arena_agent_path(agent.slug)
    { "#transactions" => "trades_page=2", "#decision-log" => "page=2" }.each do |section, query|
      wait_for_turbo { within(section) { click_link "2" } }

      expect(page.current_url).to end_with("/alpha-arena/far-down?#{query}#{section}")
      expect(space_above(section)).to be_between(0, 60)
    end

    select "25", from: "items"
    expect(page).to have_css("#decision-log article", count: 12)
    expect(space_above("#decision-log")).to be_between(0, 60)
  end

  it "forgets the page of the list beside it at a new size" do
    visit alpha_arena_agent_path(agent.slug, trades_page: 2)
    select "25", from: "items"

    expect(page).to have_current_path(%r{/alpha-arena/far-down\?items=25#decision-log\z}, url: true)
  end
end

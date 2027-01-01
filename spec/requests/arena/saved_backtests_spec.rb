# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backtests saved under a name" do
  include ActiveSupport::Testing::TimeHelpers

  let(:owner) { create(:user) }
  let!(:backtest) { create(:arena_backtest, :own_rules, user: owner) }

  def save_as(name, test: backtest) = patch(arena_backtest_path(test), params: { backtest: { name: name } })
  def rows = response.parsed_body.css("tbody tr td:first-child a").map { |link| link.text.squish }
  def headings = response.parsed_body.css("h2").map { |heading| heading.text.squish }

  context "with their owner signed in" do
    before { sign_in owner }

    it "keeps the name, tidied, and shows it at the top of the result", :aggregate_failures do
      save_as "  RSI   under 30 "
      expect(response).to redirect_to(arena_backtest_path(backtest))
      follow_redirect!

      expect(response.body).to include("Saved. It is now at the top of your tests.")
      expect(response.parsed_body.at_css("h1").text).to eq("RSI under 30")
      expect(response.parsed_body.at_css("h1 + p").text).to eq("Custom rules on stocks")
      expect(response.parsed_body.at_css(".arena-save summary").text).to eq("Rename")
      expect(response.parsed_body.at_css(".arena-save input[type=text]")["value"]).to eq("RSI under 30")
    end

    it "lists those with a name first, each with what it tested below", :aggregate_failures do
      get arena_backtests_path
      expect(headings).to be_empty
      expect(response.body).to include("Every test stays in your list.")

      travel_to(1.hour.from_now) { create(:arena_backtest, :succeeded, user: owner) }
      save_as "RSI under 30"
      get arena_backtests_path

      expect(headings).to eq(["Saved under a name", "All the others"])
      expect(rows).to eq(["RSI under 30", "Momentum Rider"])
      expect(response.parsed_body.at_css("tbody td").text).to include("Buys when its 14-day RSI is below 30")
    end

    it "names the strategy of one that has no rules to sum up" do
      house = create(:arena_backtest, :succeeded, user: owner)
      save_as "Weekly test", test: house
      get arena_backtests_path

      expect(response.parsed_body.at_css("tbody td").text.squish).to start_with("Weekly test Momentum Rider")
    end

    it "says what each came to beside simply holding, or why it has no result yet", :aggregate_failures do
      backtest.update!(benchmark_symbol: "SPY", benchmark_return_pct: 5)
      create(:arena_backtest, user: owner, status: "running")
      get arena_backtests_path

      running, finished = response.parsed_body.css("tbody tr").map { |row| row.css("td").map { |cell| cell.text.squish } }
      expect(response.parsed_body.css("thead th").map(&:text)).to eq(["Strategy", "Dates", "$100k became", "Return", "Simply holding"])
      expect(running.values_at(0, 2, 3, 4)).to eq(["Momentum Rider Running Rounds: 1 week Mar 3 to Mar 28, 2025", "—", "—", "—"])
      expect(finished.values_at(0, 2, 3, 4)).to eq(["Custom rules Stocks. Buys when its 14-day RSI is below 30. Sells when its 14-day RSI is above 90 Mar 3 to Apr 30, 2025",
                                                    "$112,000 +12.00%", "+12.00%", "+5.00% SPY"])
    end

    it "goes from one page to the next with them first, whatever their age", :aggregate_failures do
      create_list(:arena_backtest, 2, :succeeded, user: owner)
      save_as "RSI under 30"

      pages = [1, 2].map do |page|
        get arena_backtests_path(items: 2, page: page)
        [headings, rows]
      end
      expect(pages).to eq([[["Saved under a name", "All the others"], ["RSI under 30", "Momentum Rider"]], [[], ["Momentum Rider"]]])
    end

    it "says nothing of others once every one has a name" do
      save_as "RSI under 30"
      get arena_backtests_path

      expect(headings).to eq(["Saved under a name"])
    end

    it "takes the name away again, and keeps the test", :aggregate_failures do
      save_as "RSI under 30"
      save_as ""
      follow_redirect!

      expect(response.body).to include("The name is removed. The test is still in your list.")
      expect(response.parsed_body.at_css("h1").text).to eq("Custom rules on stocks")
      expect(backtest.reload.name).to be_nil
    end

    it "refuses a name that is too long, and keeps the one before", :aggregate_failures do
      save_as "RSI under 30"
      save_as "a" * 81

      expect(flash[:alert]).to eq("Name is too long (maximum is 80 characters)")
      expect(backtest.reload.name).to eq("RSI under 30")
    end

    it "takes a name that nobody could see for none" do
      save_as "\u200B \u2060"

      expect(backtest.reload.name).to be_nil
    end

    it "gives its name to the agent it is run live as, and keeps it out of the address", :aggregate_failures do
      save_as "RSI under 30"
      follow_redirect!
      address = response.parsed_body.at_css("a[href*='#{new_arena_agent_path}']")["href"]
      get address

      expect(CGI.unescape(address)).not_to include("RSI")
      expect(response.parsed_body.at_css("input[name=name]")["value"]).to eq("RSI under 30")
    end

    it "offers no name before there is a result" do
      get arena_backtest_path(create(:arena_backtest, user: owner, status: "running"))

      expect(response.parsed_body.at_css(".arena-save")).to be_nil
    end

    it "is found from the Arena" do
      get alpha_arena_path

      expect(response.parsed_body.css("main a").pluck("href")).to include(arena_backtests_path)
    end

    it "speaks French", :aggregate_failures do
      patch arena_backtest_path(backtest), params: { backtest: { name: "RSI sous 30" } }, headers: { "Accept-Language" => "fr" }
      get arena_backtests_path, headers: { "Accept-Language" => "fr" }

      expect(response.body).to include("Enregistré. Il est maintenant en haut de la liste de vos tests.")
      expect(headings).to eq(["Enregistrés sous un nom"])
    end
  end

  it "keeps the name from anyone else with the link", :aggregate_failures do
    backtest.update!(name: "My secret plan")

    [nil, create(:user)].each do |visitor|
      sign_in visitor if visitor
      get arena_backtest_path(backtest)

      expect(response.body).not_to include("My secret plan")
      expect(response.parsed_body.at_css(".arena-save")).to be_nil
    end
    get new_arena_agent_path(from: backtest.token)
    expect(response.parsed_body.at_css("input[name=name]")["value"]).to be_nil
  end

  it "names no one else's test, nor any without an account", :aggregate_failures do
    save_as "Mine now"
    expect(response).to redirect_to(new_user_session_path)

    sign_in create(:user)
    save_as "Mine now"
    expect(response).to have_http_status(:not_found)
    expect(backtest.reload.name).to be_nil
  end

  it "leaves out of the Arena the list of a member without any test" do
    sign_in create(:user)
    get alpha_arena_path

    expect(response.parsed_body.css("main a").pluck("href")).not_to include(arena_backtests_path)
  end

  it "takes a name for one that stopped halfway without taking it for one that runs", :aggregate_failures do
    stopped = travel_to(4.hours.ago) { create(:arena_backtest, user: owner, status: "running", started_at: Time.current) }

    expect(stopped.update(name: "Long one")).to be(true)
    expect(stopped.reload).to be_stalled
    expect(Arena::Backtest.in_progress).to be_empty
  end

  it "takes one for a test that could no longer be started" do
    backtest.update_columns(ends_on: backtest.starts_on + 1)

    expect(backtest.reload.update(name: "Too short today")).to be(true)
  end
end

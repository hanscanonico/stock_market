# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena at current prices" do
  include ActiveJob::TestHelper

  include_context "with live quotes"
  include_context "with a board under way"

  def ask(path) = get(path, headers: { "Accept" => "text/vnd.turbo-stream.html" })
  def texts(css) = response.parsed_body.css(css).map { |node| node.text.squish }
  def board = texts("tbody tr").map { |row| row[/\A(?:\d )?(?:Bold|Steady|S&P 500)/] }
  def next_update = response.headers["X-Next-Update"].to_i

  describe "the leaderboard" do
    it "ranks the agents by their last turn until the prices come, then by them", :aggregate_failures do
      get "/alpha-arena"
      expect(board).to eq(["1 Steady", "S&P 500", "2 Bold"])
      expect(response.body).to include("Closing prices of Dec 22, 2026", "Figures are updated once a day.")
      expect(response.parsed_body.at_css("#live_arena")["data-live-quotes-url-value"]).to eq("/live-arena?horizon=week")

      publish_board
      ask("/live-arena?horizon=week")
      expect(board).to eq(["1 Bold", "S&P 500", "2 Steady"])
      expect(texts("tbody td:nth-child(3)")).to eq(["+20.00%", "+1.00%", "-1.00%"])
      expect(response.body).to include("Prices of Dec 23, 2026, 12:00 PM in New York", "Returns and values follow current prices")
      expect(next_update).to eq(60)
    end

    it "opens at current prices if they are at hand, in French too", :aggregate_failures do
      publish_board
      get "/fr/alpha-arena"

      expect(board).to eq(["1 Bold", "S&P 500", "2 Steady"])
      expect(response.body).to include("Prix du 23 décembre 2026, 12:00 à New York")
      expect(response.parsed_body.at_css("#live_arena")["data-live-quotes-url-value"]).to eq("/fr/live-arena?horizon=week")
    end

    it "changes nothing on the page while prices are on their way, and asks for them", :aggregate_failures do
      ask("/live-arena?horizon=week")

      expect(response).to have_http_status(:ok)
      expect(response.body).to be_empty
      expect(next_update).to eq(1)
      expect(enqueued_jobs.map { |job| job["arguments"].first.sort }).to eq([%w[BOLD SPY STDY]])
    end

    it "goes back to the last turn once no price can come" do
      LiveQuotes::Board.pause(15.minutes)
      ask("/live-arena?horizon=week")

      expect(board).to eq(["1 Steady", "S&P 500", "2 Bold"])
    end
  end

  describe "the Claude page" do
    before do
      bold.agent.update!(strategy_key: "claude_opus")
      steady.agent.update!(strategy_key: "random_monkey")
    end

    def standing = texts("#live_claude p, template p").first

    def shared_figures(path)
      get path
      [texts(".arena-benchmark-row td.font-mono").first, response.body.scan("Joined on Dec 21, 2026").size, texts("p.text-right").first]
    end

    def rows = response.parsed_body.css("#live_claude tbody tr, template tbody tr").map { |row| row.css("th, td").map { it.text.squish } }

    it "shows the round under way at the last turn until the prices come, then at them", :aggregate_failures do
      get "/alpha-arena/claude", headers: { "Sec-Fetch-Dest" => "document" }
      expect(standing).to eq("In the round that began on Dec 21, 2026 (1 week), none of the 1 Claude models is ahead of the S&P 500.")
      expect(rows).to eq([["Steady", "+4.00%", "+2.00 pts"], ["S&P 500 (SPY)", "+2.00%", ""], ["Bold", "+1.00%", "-1.00 pts"]])
      expect(response.parsed_body.at_css("#live_claude")["data-live-quotes-url-value"]).to eq("/live-arena/claude?horizon=week")
      expect(enqueued_jobs.map { |job| job["arguments"].first.sort }).to eq([%w[BOLD SPY STDY]])

      publish_board
      ask("/live-arena/claude?horizon=week")
      expect(response.parsed_body.css("turbo-stream").pluck("target")).to eq(%w[live_claude])
      expect(rows).to eq([["Bold", "+20.00%", "+19.00 pts"], ["S&P 500 (SPY)", "+1.00%", ""], ["Steady", "-1.00%", "-2.00 pts"]])
      expect(standing).to end_with("1 of the 1 Claude models is ahead of the S&P 500.")
      expect(response.body).to include("Prices of Dec 23, 2026, 12:00 PM in New York")
      expect(next_update).to eq(60)
    end

    it "leaves out the other strategies, the members' agents and the other rounds", :aggregate_failures do
      board_round("Rules", bold_stock).agent.update!(strategy_key: "momentum_5d")
      board_round("Mine", bold_stock).agent.update!(strategy_key: "random_monkey", user: create(:user, :pro))
      board_round("Longer", bold_stock).agent.update!(strategy_key: "claude_sonnet", horizon: "month")
      get "/fr/alpha-arena/claude"

      expect(rows.map(&:first)).to eq(["Steady", "S&P 500 (SPY)", "Bold"])
      expect(response.parsed_body.at_css("#round-under-way a[href*='horizon']")["href"]).to eq("/fr/alpha-arena?horizon=week")
      expect(standing).to start_with("Dans la manche commencée le 21 décembre 2026 (1 semaine), aucun des")
    end

    it "counts no model as ahead by a gap that reads as zero" do
      publish_board(bold: 101.004, steady: 99.0, index: 505.0)
      get "/alpha-arena/claude"

      expect([standing, rows.first.last]).to match([/none of the 1/, "0.00 pts"])
    end

    it "gives the S&P 500 as the leaderboard does, though another agent began earlier", :aggregate_failures do
      seed_asset_values(spy, [monday - 3]) { { close: 490 } }
      value_round(board_round("Rules", bold_stock, started_on: monday - 3), on: tuesday)
      expect(shared_figures("/alpha-arena/claude")).to eq(["+4.08%", 2, "Closing prices of Dec 22, 2026"])
      expect(shared_figures("/alpha-arena")).to eq(shared_figures("/alpha-arena/claude"))

      publish_board
      expect(shared_figures("/alpha-arena/claude")).to eq(["+3.06%", 2, "Prices of Dec 23, 2026, 12:00 PM in New York"])
      expect(shared_figures("/alpha-arena")).to eq(shared_figures("/alpha-arena/claude"))
    end

    it "dates its figures as the leaderboard does while a turn is under way", :aggregate_failures do
      seed_asset_values(spy, [tuesday + 1]) { { close: 520 } }
      seed_asset_values(bold_stock, [tuesday + 1]) { { close: 105 } }
      value_round(board_round("Rules", bold_stock), on: tuesday + 1)

      expect(shared_figures("/alpha-arena/claude")).to eq(["+4.00%", 0, "Closing prices of Dec 23, 2026"])
      expect(shared_figures("/alpha-arena")).to eq(shared_figures("/alpha-arena/claude"))
    end

    it "keeps to the round on screen, and says nothing of one without a figure of a Claude model", :aggregate_failures do
      month = board_round("Longer", bold_stock).tap { |round| round.agent.update!(strategy_key: "claude_sonnet", horizon: "month") }
      publish_board
      ask("/live-arena/claude?horizon=month")
      expect(rows.map(&:first)).to eq(["Longer", "S&P 500 (SPY)"])

      month.update!(status: "settled")
      ask("/live-arena/claude?horizon=month")
      expect(response).to have_http_status(:no_content)

      bold.agent.update!(strategy_key: "momentum_5d")
      ask("/live-arena/claude?horizon=week")
      expect(response).to have_http_status(:no_content)
      get "/alpha-arena/claude"
      expect(response.parsed_body.at_css("#round-under-way")).to be_nil
    end

    it "counts only the models that have a figure", :aggregate_failures do
      create(:arena_agent, horizon: "week", strategy_key: "claude_haiku", name: "Late")
      get "/alpha-arena/claude"

      expect(standing).to end_with("none of the 1 Claude models is ahead of the S&P 500.")
      expect(rows.map(&:first)).to eq(["Steady", "S&P 500 (SPY)", "Bold"])
    end
  end

  describe "an agent's page" do
    # [whose, price, fetched at]
    def holding_prices
      response.parsed_body.css("[data-price]").map { it.to_h.values_at("data-price-of", "data-price", "data-price-at") }
    end

    it "values its holdings, its round and the index at the same moment", :aggregate_failures do
      publish_board
      ask("/live-arena/bold")

      expect(texts(".arena-stat-value").first(4)).to eq(["+20.00%", "+1.00%", "+19.00 pts", "$120,000"])
      expect(texts("tbody td").last(2)).to eq(["$120.00", "$20,000.00"])
      expect(response.parsed_body.css("turbo-stream").pluck("target")).to eq(%w[live_agent live_agent_positions])
    end

    it "tells the age of a holding's price, so that the page can colour a change", :aggregate_failures do
      get "/alpha-arena/bold"
      expect(holding_prices).to eq([["BOLD", "101.0", nil]])

      publish_board
      ask("/live-arena/bold")
      expect(holding_prices).to eq([["BOLD", "120.0", Time.current.to_i.to_s]])
    end

    it "shows the last turn while no price is at hand", :aggregate_failures do
      get "/alpha-arena/bold"

      expect(texts(".arena-stat-value").first(4)).to eq(["+1.00%", "+2.00%", "-1.00 pts", "$101,000"])
      expect(texts(".arena-stats-date").sole).to eq("Closing prices of Dec 22, 2026. Figures are updated once a day.")
    end

    it "describes the last turn to search engines, whatever the page shows", :aggregate_failures do
      publish_board
      get "/alpha-arena/bold"

      expect(texts(".arena-stat-value").first).to eq("+20.00%")

      description = response.parsed_body.at_css("meta[name=description]")["content"]
      expect(description).to include("+1.00%", "+2.00%")
      expect(description).not_to include("20.00%")
    end

    it "keeps a private agent to its owner", :aggregate_failures do
      agent = create(:arena_agent, :private_agent, slug: "secret")
      create(:arena_round, agent: agent, ends_on: nil)
      ask("/live-arena/secret")
      expect(response).to have_http_status(:not_found)

      login_as(agent.user, scope: :user)
      ask("/live-arena/secret")
      expect(response).to have_http_status(:ok)
    end

    it "has nothing to follow before its first round" do
      create(:arena_agent, slug: "waiting")
      ask("/live-arena/waiting")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "a member's agents" do
    let(:owner) { create(:user, :pro) }

    it "follow the prices, beside one that hasn't started", :aggregate_failures do
      bold.agent.update!(user: owner, public: false, horizon: "continuous")
      create(:arena_agent, :private_agent, user: owner, name: "Waiting")
      login_as(owner, scope: :user)
      publish_board
      ask("/alpha-arena/agents/live")

      expect(texts("tbody tr").find { |row| row.start_with?("Bold") }).to include("+20.00% $120,000.00")
      expect(texts("tbody tr").find { |row| row.start_with?("Waiting") }).to include("Starts on the next daily turn")
      expect(response.body).to include("Prices of Dec 23, 2026")
    end

    it "are asked for by their owner only, whom signing in doesn't send to that address", :aggregate_failures do
      ask(live_arena_agents_path)

      expect(response).to have_http_status(:no_content)
      expect(session["user_return_to"]).to be_nil
    end
  end

  it "keeps the feed at the closes" do
    publish_board
    get "/alpha-arena/feed.atom"

    expect(response.body).not_to include("20.00%")
  end

  it "is off with the switch", :aggregate_failures do
    Flipper.disable(:live_quotes)
    ask("/live-arena?horizon=week")
    expect(response).to have_http_status(:not_found)

    get "/alpha-arena"
    expect(response.body).not_to include("live-arena")
    expect(texts(".arena-notes p").first).to eq("Figures are updated once a day.")
  end
end

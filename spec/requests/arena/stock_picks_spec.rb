# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena stock picks page" do
  include ActiveSupport::Testing::TimeHelpers

  let(:monday) { Date.new(2026, 11, 2) }
  let(:spy) { create(:etf, symbol: "SPY") }
  let(:rising) { create(:stock, symbol: "PANW", name: "Palo Alto Networks") }
  let(:falling) { create(:stock, symbol: "NET", name: "Cloudflare") }
  let(:html) { response.parsed_body }
  let(:opus) { claude("opus", "week") }
  let(:haiku) { claude("haiku", "month") }

  before do
    travel_to Time.utc(2026, 11, 5, 11)
    close(spy, 0 => 100, 1 => 100, 2 => 101)
    close(rising, 0 => 50, 2 => 55)
    close(falling, 0 => 50, 1 => 44, 2 => 40)
  end

  def claude(model, horizon)
    create(:arena_agent, strategy_key: "claude_#{model}", horizon: horizon, name: "Claude #{model.capitalize}")
  end

  def close(asset, closes)
    closes.each { |day, price| create(:stock_value, asset: asset, date: monday + day, base_price: price) }
    asset.update!(current_price_date: monday + closes.keys.last)
  end

  def round_of(agent)
    agent.current_round ||
      create(:arena_round, agent: agent, horizon: agent.horizon, started_on: monday, ends_on: monday + 6).tap do |round|
        create(:arena_snapshot, round: round, date: monday + 2)
      end
  end

  def buy(agent, asset, on: monday, **)
    create(:arena_position, round: round_of(agent), asset: asset, entry_date: on, **)
    create(:arena_trade, round: round_of(agent), asset: asset, side: "buy", executed_on: on)
  end

  def decide(agent, on:, **reasons)
    picks = reasons.map { |symbol, reason| { asset_id: Asset.find_by(symbol: symbol).id, symbol: symbol, reason: reason } }
    create(:arena_decision, agent: agent, as_of: on, picks: picks)
  end

  def text(selector) = html.at(selector).text.squish

  def rows = html.css("table tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }

  context "with two agents that hold instruments" do
    before do
      buy(opus, rising)
      buy(haiku, rising, on: monday + 2)
      buy(haiku, falling, on: monday + 1)
      create(:arena_position, round: round_of(opus), asset: falling, entry_date: monday, exit_date: monday + 2, status: "closed")
      create(:arena_trade, round: round_of(opus), asset: falling, side: "sell", executed_on: monday + 2)
      decide(opus, on: monday, PANW: "an older reason")
      decide(opus, on: monday + 2, NET: "sold since", PANW: "ranked second")
      decide(haiku, on: monday + 2, PANW: "ranked first")
    end

    it "opens with the most widely held, and says how the purchases have done", :aggregate_failures do
      get "/alpha-arena/stock-picks"

      lead = "On Nov 4, 2026, the Claude agents of the Alpha Arena held 2 different instruments, bought with fake " \
             "money. The most widely held was Palo Alto Networks (PANW), by 2 agents."
      expect(text(".arena-lead")).to eq(lead)
      expect(html.at("meta[name=description]")["content"]).to eq(lead)
      expect(text(".assets-table-container + p")).to include("leaves out everything Claude has already sold")
      expect(text(".arena-header")).to include("33% of their purchases did better than the S&P 500 over the same days, out of 3")
    end

    it "measures only the purchases still held, and leaves out an agent that sold" do
      get "/alpha-arena/stock-picks"

      expect(rows).to eq([["PANW Palo Alto Networks", "2 of 2 Haiku, Opus", "+10.00%", "+1.00%"],
                          ["NET Cloudflare", "1 of 2 Haiku", "-9.09%", "+1.00%"]])
    end

    it "lists the last day's trades and the best ranked reason of the newest day", :aggregate_failures do
      get "/alpha-arena/stock-picks"

      expect(html.css(".arena-traded dt, .arena-traded dd").map { |cell| cell.text.squish }).to eq(%w[Bought PANW Sold NET])
      notes = html.css(".asset-claude-quotes li").map { |note| note.text.squish }
      expect(notes).to eq(["Palo Alto Networks (PANW) Claude Haiku (1 Month), Nov 4, 2026 ranked first"])
    end

    it "tells nothing of an older sale, nor of an agent that has yet to play that day" do
      sonnet = claude("sonnet", "two_weeks")
      buy(sonnet, rising)
      create(:arena_position, round: round_of(sonnet), asset: falling, entry_date: monday, exit_date: monday + 1, status: "closed")
      round_of(sonnet).snapshots.destroy_all
      get "/alpha-arena/stock-picks"

      expect(html.css(".arena-traded dd").map { |cell| cell.text.squish }).to eq(%w[PANW NET])
    end

    it "gives no reason from an answer that failed, or that came before the day's trades" do
      create(:arena_decision, agent: opus, as_of: monday + 3, picks: opus.decisions.last.picks)
      haiku.decisions.last.update!(status: "failed")
      get "/alpha-arena/stock-picks"

      expect(html.at(".asset-claude-quotes").text.squish).to include("Claude Opus (1 Week), Nov 4, 2026 ranked second")
    end

    it "leaves out an agent that no longer plays" do
      buy(create(:arena_agent, strategy_key: "claude_sonnet", active: false), create(:stock, symbol: "PEP"))
      get "/alpha-arena/stock-picks"

      expect(rows.map(&:first)).to eq(["PANW Palo Alto Networks", "NET Cloudflare"])
    end

    it "is translated", :aggregate_failures do
      get "/fr/alpha-arena/stock-picks"

      expect(text("h1")).to eq("Actions choisies par l'IA : ce que Claude détient, et pourquoi")
      expect(text(".arena-lead")).to end_with("Le plus répandu : Palo Alto Networks (PANW), chez 2 agents.")
      expect(rows.first).to eq(["PANW Palo Alto Networks", "2 sur 2 Haiku, Opus", "+10,00 %", "+1,00 %"])
    end

    it "is in the sitemap and linked from Claude's record", :aggregate_failures do
      get "/sitemap.xml"
      expect(response.body).to include("https://vantage-ledger.com/fr/alpha-arena/stock-picks")

      get "/alpha-arena/claude"
      expect(html.css("a[href='/alpha-arena/stock-picks']").map(&:text)).to eq(["AI stock picks: what Claude holds, and why", "AI stock picks"])
    end
  end

  context "with a round that ended on the last day of trades" do
    let(:kept) { create(:stock, symbol: "KO") }

    before do
      older = create(:arena_round, agent: opus, started_on: monday - 7, ends_on: monday - 1, status: "settled")
      create(:arena_position, round: older, asset: create(:stock, symbol: "OLD"), entry_date: monday - 7)
      ended = round_of(opus)
      [rising, falling, kept].each { |asset| buy(opus, asset) }
      ended.update!(status: "settled")
      ended.snapshots.destroy_all # as if it had ended the day before
      opened = create(:arena_round, agent: opus, started_on: monday + 2, ends_on: monday + 9)
      create(:arena_snapshot, round: opened, date: monday + 2)
      opus.reload
      [kept, create(:stock, symbol: "PEP")].each { |asset| buy(opus, asset, on: monday + 2) }
    end

    it "tells what the agent dropped, and leaves out what it bought again" do
      get "/alpha-arena/stock-picks"

      expect(html.css(".arena-traded dd").map { |cell| cell.text.squish }).to eq(["PEP", "NET · PANW"])
    end
  end

  context "with several instruments held as widely" do
    it "names them together" do
      [opus, haiku].product([rising, falling]).each { |agent, asset| buy(agent, asset) }
      get "/alpha-arena/stock-picks"

      expect(text(".arena-lead")).to end_with(
        "The most widely held were Cloudflare (NET) and Palo Alto Networks (PANW), each by 2 agents."
      )
    end

    it "names none of more than three" do
      assets = [rising, falling, create(:stock), create(:stock)]
      [opus, haiku].product(assets).each { |agent, asset| buy(agent, asset) }
      get "/alpha-arena/stock-picks"

      expect(text(".arena-lead")).to end_with("held 4 different instruments, bought with fake money.")
    end

    it "names none that a single agent holds" do
      buy(opus, rising)
      get "/alpha-arena/stock-picks"

      expect(text(".arena-lead")).to end_with("held 1 instrument, bought with fake money.")
    end
  end

  context "with a purchase made at the latest close" do
    it "shows a dash, and says that it is too early to judge", :aggregate_failures do
      buy(opus, rising, on: monday + 2)
      get "/alpha-arena/stock-picks"

      expect(rows).to eq([["PANW Palo Alto Networks", "1 of 1 Opus", "—", "—"]])
      expect(text(".arena-header")).to include("It is too early to say")
    end
  end

  it "leads to Claude's record while no Claude agent holds anything" do
    buy(create(:arena_agent, strategy_key: "random_monkey", horizon: "week"), rising)
    get "/alpha-arena/stock-picks"

    expect(response).to redirect_to("/alpha-arena/claude")
  end

  it "keeps its address from an agent of the same name" do
    expect(create(:arena_agent, name: "Stock picks", slug: nil).slug).to eq("stock-picks-agent")
  end
end

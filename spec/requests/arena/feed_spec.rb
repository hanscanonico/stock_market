# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The Arena's feed" do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus", name: "Claude Opus", horizon: "week") }
  let(:round) { create(:arena_round, agent: opus, started_on: monday, ends_on: monday + 6) }
  let(:nasdaq) { create(:index, symbol: "^IXIC") }

  def decide(day:, agent: opus, **attributes)
    create(:arena_decision, agent: agent, as_of: monday + day, rationale: "Calm & steady names.", **attributes)
  end

  def feed(path = "/alpha-arena/feed.atom")
    get path
    Nokogiri::XML(response.body, &:strict).remove_namespaces!
  end

  def titles(document = feed) = document.xpath("//entry/title").map(&:text)

  it "is an Atom feed that anyone can keep for a quarter of an hour", :aggregate_failures do
    document = feed

    expect(response.media_type).to eq("application/atom+xml")
    expect(response.headers["Cache-Control"]).to eq("max-age=900, public")
    expect(document.at_xpath("/feed/link[@rel='self']/@href").value).to eq("http://www.example.com/alpha-arena/feed.atom")
    expect(document.xpath("//entry")).to be_empty
  end

  it "tells what each model decided on a day, with whole addresses", :aggregate_failures do
    create(:arena_trade, round: round, asset: nasdaq, side: "buy", executed_on: monday)
    decide(day: 0)
    decide(day: 0, agent: create(:arena_agent, strategy_key: "claude_haiku", name: "Claude Haiku", horizon: "week"))

    document = feed
    content = Nokogiri::HTML5.fragment(document.at_xpath("//entry/content").text)

    expect(titles(document)).to eq(["What Claude decided on Nov 2, 2026"])
    expect(content.css("h3").map(&:text)).to eq(["Claude Haiku (1 Week)", "Claude Opus (1 Week)"])
    expect(content.css("p").map(&:text)).to eq(["No trade", "Calm & steady names.", "Bought ^IXIC", "Calm & steady names."])
    expect(content.css("a").pluck("href")).to include("http://www.example.com/instruments/%5EIXIC",
                                                      "http://www.example.com/alpha-arena/#{opus.slug}")
  end

  it "tells who won each finished round, before the decisions of the day it closed", :aggregate_failures do
    settled = create(:arena_round, :settled, agent: opus, started_on: monday, ends_on: monday + 6, rank: 1,
                                             return_pct: 4, benchmark_return_pct: 1)
    create(:arena_snapshot, round: settled, date: monday + 7)
    [6, 7].each { |day| decide(day: day) }

    document = feed

    expect(titles(document)).to eq(["Alpha Arena Results, 1 Week: Nov 2 to Nov 9, 2026",
                                    "What Claude decided on Nov 9, 2026", "What Claude decided on Nov 8, 2026"])
    expect(document.at_xpath("//entry/content").text).to include("Claude Opus came first with +4.00%")
    expect(document.at_xpath("//entry/link/@href").value).to end_with("/alpha-arena/results/week/2026-11-08")
  end

  it "leaves out standings that can still change, failed calls, other round lengths and retired agents" do
    create(:arena_round, :settled, agent: opus, started_on: monday, ends_on: monday + 6, rank: 1, benchmark_return_pct: 1)
    create(:arena_round, agent: create(:arena_agent, horizon: "week"), started_on: monday, ends_on: monday + 6)
    decide(day: 0, status: "failed")
    decide(day: 1, agent: create(:arena_agent, strategy_key: "claude_opus", horizon: "month"))
    decide(day: 2, agent: create(:arena_agent, strategy_key: "claude_opus", horizon: "week", active: false))

    expect(titles).to be_empty
  end

  it "gives an entry an id that holds neither the server's address nor the time" do
    decide(day: 0)

    expect(feed.xpath("//entry/id").map(&:text)).to eq(["tag:vantage-ledger.com,2026:alpha-arena/en/claude/2026-11-02"])
  end

  it "speaks French at its French address", :aggregate_failures do
    decide(day: 0)
    document = feed("/fr/alpha-arena/feed.atom")

    expect(titles(document)).to eq(["Ce que Claude a décidé le 2 novembre 2026"])
    expect(document.at_xpath("//entry/link/@href").value).to eq("http://www.example.com/fr/alpha-arena/claude")
  end

  it "is announced to feed readers on the Arena's pages, in their language", :aggregate_failures do
    ["/alpha-arena", "/alpha-arena/claude", "/fr/alpha-arena/results"].each do |path|
      get path
      link = response.parsed_body.at("head link[type='application/atom+xml']")

      expect(link["href"]).to eq("http://www.example.com#{'/fr' if path.start_with?('/fr')}/alpha-arena/feed.atom")
    end
  end
end

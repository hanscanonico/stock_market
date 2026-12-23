# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The Arena's feed" do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus", name: "Claude Opus", horizon: "week") }
  let(:round) { create(:arena_round, agent: opus, started_on: monday, ends_on: monday + 6) }

  def decide(day:, in_round: round, **attributes)
    create(:arena_decision, agent: in_round.agent, as_of: monday + day, rationale: "Calm & steady names.", **attributes)
  end

  def end_turn(day:, in_round: round, at: Time.utc(2026, 11, 3 + day, 6, 5))
    create(:arena_snapshot, round: in_round, date: monday + day, created_at: at)
  end

  def round_of(strategy_key, **attributes)
    create(:arena_round, agent: create(:arena_agent, strategy_key: strategy_key, horizon: "week", **attributes),
                         started_on: monday, ends_on: monday + 6)
  end

  def feed(path = "/alpha-arena/feed.atom", **)
    get(path, **)
    Nokogiri::XML(response.body, &:strict).remove_namespaces!
  end

  def texts(xpath, document = feed) = document.xpath(xpath).map(&:text)
  def content(document) = Nokogiri::HTML5.fragment(document.at_xpath("//entry/content").text)

  it "is an Atom feed that anyone can keep for a quarter of an hour", :aggregate_failures do
    document = feed

    expect(response.media_type).to eq("application/atom+xml")
    expect(response.headers["Cache-Control"]).to eq("max-age=900, public")
    expect(document.at_xpath("/feed/link[@rel='self']/@href").value).to eq("http://www.example.com/alpha-arena/feed.atom")
    expect(document.xpath("//entry")).to be_empty
  end

  it "is the same for everyone, as a copy may be shared", :aggregate_failures do
    sign_in create(:user)
    get "/watchlist"
    document = feed(headers: { "Accept-Language" => "fr" })

    expect(document.at_xpath("/feed/@lang").value).to eq("en")
    expect(response.headers["Set-Cookie"]).to be_blank
  end

  it "takes its language from the path alone, as the pages do", :aggregate_failures do
    ["xx", "", "fr", ["fr"], { a: "fr" }].each do |locale|
      expect(texts("/feed/@lang", feed(params: { locale: locale }))).to eq(["en"])
    end
    expect(texts("/feed/@lang", feed("/fr/alpha-arena/feed.atom", params: { locale: "en" }))).to eq(["fr"])
  end

  it "tells what each model decided on a day, with whole addresses", :aggregate_failures do
    create(:arena_trade, round: round, asset: create(:index, symbol: "^IXIC"), side: "buy", executed_on: monday)
    [round, round_of("claude_haiku", name: "Claude Haiku")].each do |played|
      decide(day: 0, in_round: played)
      end_turn(day: 0, in_round: played)
    end

    document = feed
    entry = content(document)

    expect(texts("//entry/title", document)).to eq(["What Claude decided on Nov 2, 2026"])
    expect(entry.css("h3").map(&:text)).to eq(["Claude Haiku (1 Week)", "Claude Opus (1 Week)"])
    expect(entry.css("p").map(&:text)).to eq(["No trade", "Calm & steady names.", "Bought ^IXIC", "Calm & steady names."])
    expect(entry.css("p[lang=en]").size).to eq(2)
    expect(entry.css("a").pluck("href")).to include("http://www.example.com/instruments/%5EIXIC",
                                                    "http://www.example.com/alpha-arena/#{opus.slug}")
  end

  it "waits for the end of the turn, as the trades come minutes after the decision", :aggregate_failures do
    decide(day: 0, created_at: Time.utc(2026, 11, 3, 6, 0))
    expect(texts("//entry/title")).to be_empty

    end_turn(day: 0, at: Time.utc(2026, 11, 3, 6, 5))
    expect(texts("//entry/updated")).to eq(["2026-11-03T06:05:00Z"])
  end

  it "says so if a model's call failed" do
    decide(day: 0, status: "failed", rationale: nil)
    end_turn(day: 0)

    expect(content(feed).css("p").map(&:text))
      .to eq(["The model call failed, so the agent made no trades this turn."])
  end

  it "tells who won each finished round, before the decisions of the day it closed", :aggregate_failures do
    round.update!(status: "settled", rank: 1, return_pct: 4, benchmark_return_pct: 1)
    [6, 7].each do |day|
      decide(day: day)
      end_turn(day: day)
    end

    document = feed

    expect(texts("//entry/title", document))
      .to eq(["Alpha Arena Results, 1 Week: Nov 2 to Nov 9, 2026",
              "What Claude decided on Nov 9, 2026", "What Claude decided on Nov 8, 2026"])
    expect(content(document).text).to eq("Claude Opus came first with +4.00%, against +1.00% for the S&P 500.")
    expect(document.at_xpath("//entry/link/@href").value).to end_with("/alpha-arena/results/week/2026-11-08")
  end

  it "says so if a round closed late" do
    round.update!(status: "settled", rank: 1, return_pct: 4, benchmark_return_pct: 1)
    end_turn(day: 20)

    expect(content(feed).css("p").last.text)
      .to eq("This round was due to end on Nov 8, 2026. It closed late because the Arena was down.")
  end

  it "dates a round again if an agent that leaves changes its standings", :aggregate_failures do
    winner = round_of("momentum_5d", name: "Mine", user: create(:user, plan: "pro"))
    [[winner, 1, 9], [round, 2, 4]].each do |played, rank, made|
      played.update!(status: "settled", rank: rank, return_pct: made, benchmark_return_pct: 1)
    end
    Arena::Round.update_all(updated_at: 1.day.ago)

    winner.agent.destroy!
    document = feed

    expect(content(document).text).to start_with("Claude Opus came first")
    expect(Time.zone.parse(texts("//entry/updated", document).sole)).to be_within(1.minute).of(Time.current)
  end

  it "leaves out standings that can still change, other round lengths, and retired agents" do
    round.update!(status: "settled", rank: 1, return_pct: 4, benchmark_return_pct: 1)
    round_of("random_monkey")
    month = create(:arena_round, agent: create(:arena_agent, strategy_key: "claude_opus", horizon: "month"),
                                 started_on: monday, ends_on: monday + 27)
    [month, round_of("claude_opus", active: false)].each do |played|
      decide(day: 0, in_round: played)
      end_turn(day: 0, in_round: played)
    end

    expect(texts("//entry/title")).to be_empty
  end

  it "gives an entry an id that holds neither the server's address nor the time" do
    round.update!(status: "settled", rank: 1, return_pct: 4, benchmark_return_pct: 1)
    decide(day: 0)
    end_turn(day: 0)

    expect(texts("//entry/id").sort).to eq(["tag:vantage-ledger.com,2026:alpha-arena/en/claude/2026-11-02",
                                            "tag:vantage-ledger.com,2026:alpha-arena/en/results/week/2026-11-08"])
  end

  it "keeps the last twenty days" do
    21.times do |day|
      decide(day: day)
      end_turn(day: day)
    end

    expect(texts("//entry/title")).to have_attributes(size: 20, last: "What Claude decided on Nov 3, 2026")
  end

  it "speaks French at its French address", :aggregate_failures do
    decide(day: 0)
    end_turn(day: 0)
    document = feed("/fr/alpha-arena/feed.atom")

    expect(document.at_xpath("/feed/@lang").value).to eq("fr")
    expect(texts("//entry/title", document)).to eq(["Ce que Claude a décidé le 2 novembre 2026"])
    expect(document.at_xpath("//entry/link/@href").value).to eq("http://www.example.com/fr/alpha-arena/claude#decisions")
  end

  it "is announced to feed readers on the Arena's pages, in their language", :aggregate_failures do
    ["/alpha-arena", "/alpha-arena/claude", "/fr/alpha-arena/results"].each do |path|
      get path
      link = response.parsed_body.at("head link[type='application/atom+xml']")

      expect(link["href"]).to eq("http://www.example.com#{'/fr' if path.start_with?('/fr')}/alpha-arena/feed.atom")
    end
  end

  it "is linked beside Claude's decisions and under the results", :aggregate_failures do
    round.update!(status: "settled", rank: 1, return_pct: 4, benchmark_return_pct: 1)
    decide(day: 0)

    ["/alpha-arena/claude", "/alpha-arena/results"].each do |path|
      get path
      expect(response.parsed_body.at("main a[href='/alpha-arena/feed.atom']").text).to eq("Follow the Arena in a feed reader")
    end
  end
end

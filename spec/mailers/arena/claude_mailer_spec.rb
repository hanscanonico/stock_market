# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ClaudeMailer do
  include ActiveSupport::Testing::TimeHelpers

  let(:thursday) { Date.new(2026, 11, 5) }
  let(:user) { create(:user, claude_emails_through: thursday - 1) }
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus") }
  let(:haiku) { create(:arena_agent, strategy_key: "claude_haiku") }
  let(:net) { create(:stock, symbol: "NET", name: "Cloudflare") }
  let(:email) { described_class.moves(user, thursday) }
  let(:html) { email.html_part.decoded }
  let(:parts) { [Nokogiri::HTML(html).text, email.text_part.decoded].map(&:squish) }

  before { travel_to thursday.in_time_zone("UTC") + 12.hours }

  def round_of(agent, started_on: thursday - 3)
    agent.current_round ||
      create(:arena_round, agent: agent, started_on: started_on).tap { |round| create(:arena_snapshot, round: round, date: thursday) }
  end

  def buy(agent, asset, on: thursday)
    create(:arena_position, round: round_of(agent), asset: asset, entry_date: on)
    create(:arena_trade, round: round_of(agent), asset: asset, executed_on: on)
  end

  def sell(agent, asset)
    create(:arena_position, round: round_of(agent), asset: asset, entry_date: thursday - 1, exit_date: thursday, status: "closed")
    create(:arena_trade, round: round_of(agent), asset: asset, side: "sell", executed_on: thursday)
  end

  def decide(agent, asset, reason, on: thursday)
    create(:arena_decision, agent: agent, as_of: on, picks: [{ asset_id: asset.id, symbol: asset.symbol, reason: reason }])
  end

  it "tells what was bought, by how many agents and why, and what was sold", :aggregate_failures do
    [opus, haiku].each { |agent| buy(agent, net) }
    cola = create(:stock, symbol: "KO", name: "Coca-Cola")
    [opus, haiku].each { |agent| sell(agent, cola) }
    buy(opus, create(:commodity, symbol: "CC=F", name: "Cocoa"))
    decide(opus, net, "A <strong> trend.")

    expect(email.to).to eq([user.email])
    expect(email.subject).to eq("Claude bought NET and CC=F")
    expect(parts).to all(include("on Nov 5, 2026, with fake money", "Cloudflare (NET), 2 agents", "Coca-Cola (KO), 2 agents", "Cocoa (CC=F), 1 agent",
                                 "A <strong> trend.", "It is too early to say", "It isn't advice"))
    expect([html, parts.last]).to all(include("/alpha-arena/stock-picks", "/indicator_alerts#claude-emails"))
  end

  it "leaves out a reason given on another day", :aggregate_failures do
    buy(opus, net)
    decide(opus, net, "An older reason.", on: thursday - 1)

    expect(parts).to all(include("Cloudflare (NET)"))
    expect(parts.join).not_to include("An older reason.")
    expect(parts.join).not_to include("the reason that")
  end

  it "takes the reason from an agent that bought it that day", :aggregate_failures do
    buy(haiku, net, on: thursday - 1)
    buy(opus, net)
    decide(haiku, net, "Already held.")
    create(:arena_decision, agent: opus, as_of: thursday, picks: [{ asset_id: 0, symbol: "KO", reason: "First." },
                                                                  { asset_id: net.id, symbol: "NET", reason: "A new trend." }])

    expect(parts).to all(include("1 agent", "A new trend."))
    expect(parts.join).not_to include("Already held.")
  end

  it "names three of many" do
    %w[AAPL AMD KO NET PANW].each { |symbol| buy(opus, create(:stock, symbol: symbol)) }

    expect(email.subject).to eq("Claude bought AAPL, AMD, KO and 2 more")
  end

  it "tells a day with sales only", :aggregate_failures do
    sell(opus, net)

    expect(email.subject).to eq("Claude sold NET")
    expect(parts.join).not_to include("Bought")
  end

  it "writes to a French account in French", :aggregate_failures do
    user.update!(locale: "fr")
    buy(opus, net)

    expect(email.subject).to eq("Claude a acheté NET")
    expect(parts).to all(include("ont fait le 5 novembre 2026"))
    expect([html, parts.last]).to all(include("/fr/alpha-arena/stock-picks"))
  end

  it "sends nothing about a new round that opens with what its agent held" do
    buy(opus, net, on: thursday - 3)
    opus.current_round.update!(status: "settled")
    round_of(opus.reload, started_on: thursday)
    buy(opus, net)

    expect(email.message).to be_a(ActionMailer::Base::NullMail)
  end

  it "sends nothing about a day that a newer one replaced" do
    buy(opus, net)

    expect(described_class.moves(user, thursday - 1).message).to be_a(ActionMailer::Base::NullMail)
  end

  it "sends nothing once the emails are stopped" do
    buy(opus, net)
    user.update!(claude_emails_through: nil)

    expect(email.message).to be_a(ActionMailer::Base::NullMail)
  end
end

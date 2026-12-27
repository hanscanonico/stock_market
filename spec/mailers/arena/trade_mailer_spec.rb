# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::TradeMailer do
  let(:user) { create(:user, :pro) }
  let(:agent) { create(:arena_agent, :private_agent, user: user, name: "Dip Buyer", slug: "dip-buyer") }
  let(:round) { create(:arena_round, agent: agent, started_on: Date.new(2026, 12, 1), cash_balance: 103_000) }
  let(:nvda) { create(:stock, symbol: "NVDA", name: "NVIDIA") }
  let(:trades) do
    [create(:arena_trade, round: round, asset: nvda, side: "buy", cash_delta: -20_000),
     create(:arena_trade, round: round, asset: create(:stock, symbol: "KO"), side: "sell", cash_delta: 21_000)]
  end

  before do
    { Date.new(2026, 12, 1) => 100, Date.new(2026, 12, 18) => 101 }.each do |date, close|
      create(:stock_value, asset: Asset.find_by(symbol: "SPY") || create(:etf, symbol: "SPY"), date: date, base_price: close)
    end
  end

  def mail_for(trades)
    value_round(round)
    described_class.new_trades(user, trades.map(&:id))
  end

  it "says in the subject what the agent did" do
    expect(mail_for(trades).subject).to eq("Dip Buyer bought NVDA and sold KO")
    expect(mail_for(trades).to).to eq([user.email])
  end

  it "names an asset traded twice only once" do
    twice = [2.days.ago, 1.day.ago].map do |day|
      create(:arena_trade, round: round, asset: nvda, side: "buy", executed_on: day.to_date)
    end

    expect(mail_for(twice).subject).to eq("Dip Buyer bought NVDA")
  end

  it "counts the assets once there are too many to name" do
    many = create_list(:arena_trade, 4, round: round)

    expect(mail_for(many).subject).to eq("Dip Buyer bought 4 assets")
  end

  it "lists each trade and where the agent stands, in both parts" do
    mail = mail_for(trades)

    expect([mail.html_part, mail.text_part].map { |part| part.body.decoded })
      .to all(include("NVDA", "$20,000", "$103,000", "+3.00%", "+1.00%", "/alpha-arena/dip-buyer?member=true",
                      "/alpha-arena/agents", "fake money", "/unsubscribe/arena_trades/"))
  end

  it "is in French for a French account, figures included", :aggregate_failures do
    user.update!(locale: "fr")
    mail = mail_for(trades)

    expect(mail.subject).to eq("Dip Buyer a acheté NVDA et a vendu KO")
    [mail.html_part, mail.text_part].each do |part|
      body = part.body.decoded.dup.force_encoding("UTF-8")
      expect(body.tr("\u202F\u00A0", " ")).to include("20 000 $", "103 000 $", "+3,00 %")
      expect(body).not_to match(/\$\d|\d\.\d+%/)
    end
  end

  it "sends nothing for an agent deleted in the meantime" do
    mail = mail_for(trades)
    agent.destroy!

    expect(mail.message).to be_a(ActionMailer::Base::NullMail)
  end
end

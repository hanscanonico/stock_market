# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::FollowMailer do
  let(:user) { create(:user) }
  let(:follow) { create(:arena_follow, user: user, example_symbol: "QQQ") }

  before { create(:arena_backtest, :example, example_symbol: "QQQ", sides: { "2025-04-01" => "buy", "2025-04-30" => "sell" }) }

  it "tells the trade, links to the test and says it's a test", :aggregate_failures do
    email = described_class.moves(user, [follow.id])

    expect(email.to).to eq([user.email])
    expect(email.subject).to eq("“Golden cross” sold the Nasdaq-100 (QQQ)")
    [email.html_part, email.text_part].each do |part|
      expect(part.decoded).to include("“Golden cross” sold the Nasdaq-100 (QQQ)", "in cash since Apr 30, 2025",
                                      "/alpha-arena/examples/golden-cross/qqq", "advice to buy or sell", "/indicator_alerts?member=true#follows",
                                      "/unsubscribe/arena_follows/")
    end
  end

  it "announces a trade with the price that decides it, and that it can still change", :aggregate_failures do
    trade = { follow_id: follow.id, price: 612.5, at: Time.utc(2026, 12, 23, 20, 33).in_time_zone("America/New_York"),
              closes_at: 27.minutes.from_now }
    email = described_class.upcoming(user, [trade])

    expect(email.subject).to eq("“Golden cross” is about to buy the Nasdaq-100 (QQQ)")
    [email.html_part, email.text_part].each do |part|
      expect(part.decoded).to include("is about to buy the Nasdaq-100 (QQQ)", "$612.50 on Dec 23, 2026, 3:33 PM in New York",
                                      "/alpha-arena/examples/golden-cross/qqq", "the price can still change", "advice to buy or sell",
                                      "/unsubscribe/arena_follows/")
    end
  end

  it "says that an announced trade didn't come, and what the test holds", :aggregate_failures do
    email = described_class.called_off(user, [follow.id])

    expect(email.subject).to eq("“Golden cross” didn't trade the Nasdaq-100 (QQQ) after all")
    [email.html_part, email.text_part].each do |part|
      expect(part.decoded).to include("The price changed", "in cash since Apr 30, 2025", "/indicator_alerts?member=true#follows")
    end
  end

  it "writes them in French", :aggregate_failures do
    user.update!(locale: "fr")
    trade = { follow_id: follow.id, price: 612.5, at: Time.utc(2026, 12, 23, 20, 33).in_time_zone("America/New_York"),
              closes_at: 27.minutes.from_now }

    email = described_class.upcoming(user, [trade])
    expect(email.subject).to include("est sur le point d'acheter")
    expect(email.text_part.decoded).to include("612,50\u00A0$ le 23 décembre 2026, 15:33 à New York", "La clôture a lieu dans moins d'une demi-heure")
    expect(described_class.called_off(user, [follow.id]).subject).to include("n'a finalement pas passé d'ordre")
  end

  it "sends nothing about a strategy the user stopped following since" do
    id = follow.id
    follow.destroy!

    expect(described_class.moves(user, [id]).message).to be_a(ActionMailer::Base::NullMail)
  end
end

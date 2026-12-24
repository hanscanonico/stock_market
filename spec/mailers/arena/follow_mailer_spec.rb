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
                                      "/alpha-arena/examples/golden-cross/qqq", "advice to buy or sell", "/indicator_alerts#follows",
                                      "/unsubscribe/arena_follows/")
    end
  end

  it "sends nothing about a strategy the user stopped following since" do
    id = follow.id
    follow.destroy!

    expect(described_class.moves(user, [id]).message).to be_a(ActionMailer::Base::NullMail)
  end
end

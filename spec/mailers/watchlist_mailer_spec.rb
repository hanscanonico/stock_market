# frozen_string_literal: true

require "rails_helper"

RSpec.describe WatchlistMailer do
  let(:locale) { "en" }
  let(:user) { create(:user, email: "trader@example.com", locale: locale, watchlist_move_percent: 5) }
  let(:bodies) { [mail.html_part, mail.text_part].map { |part| part.decoded.gsub("&#39;", "'") } }
  let(:mail) { described_class.moves(user, moves) }
  let(:moves) { [move("NVDA", "NVIDIA Corporation")] }

  def move(symbol, name, watched: true, change: 6.2)
    asset = create(:stock, symbol: symbol, name: name, currency: "USD")
    create(:watchlist_item, user: user, asset: asset) if watched
    { asset_id: asset.id, price: 183.2, change: change, at: Time.utc(2026, 12, 23, 17).in_time_zone("America/New_York") }
  end

  it "gives the price, the change, their time, what was asked, and a way to stop", :aggregate_failures do
    expect(mail.to).to eq(["trader@example.com"])
    expect(mail.subject).to eq("NVDA: +6.20% since the last close")
    expect(bodies).to all(include("An asset on your watchlist made a big move:", "NVIDIA Corporation (NVDA)",
                                  "$183.20, +6.20% since the last close (Dec 23, 2026, 12:00 PM in New York)",
                                  "You asked to hear about moves of 5% or more."))
    expect(mail["List-Unsubscribe"].value).to include("/unsubscribe")
    expect(mail.html_part.decoded).to include('/instruments/NVDA"', '/watchlist"')
  end

  it "leaves out an asset taken off the list since" do
    expect(described_class.moves(user, [move("KO", "Coca-Cola", watched: false), *moves]).subject).to start_with("NVDA")
  end

  it "isn't sent without any asset left, nor once the emails are off", :aggregate_failures do
    gone = [move("KO", "Coca-Cola", watched: false)]
    expect { described_class.moves(user, gone).deliver_now }.not_to(change { ActionMailer::Base.deliveries.size })

    listed = moves
    user.update!(watchlist_move_percent: nil)
    expect { described_class.moves(user, listed).deliver_now }.not_to(change { ActionMailer::Base.deliveries.size })
  end

  context "with three" do
    let(:moves) { %w[A B C].map { |symbol| move(symbol, "#{symbol} Inc.") } }

    it "names them all, and no more to come" do
      expect(mail.subject).to eq("3 big moves on your watchlist: A, B, C")
    end
  end

  context "with several, in French" do
    let(:locale) { "fr" }
    let(:moves) { %w[A B C D].map { |symbol| move(symbol, "#{symbol} Inc.", change: -5.0) } }

    it "counts them and names three", :aggregate_failures do
      expect(mail.subject).to eq("4 fortes variations parmi vos favoris\u00a0: A, B, C…")
      expect(bodies).to all(include("4 de vos favoris ont fortement varié", "D Inc. (D)", "-5,00\u00A0% depuis la dernière clôture"))
    end
  end
end

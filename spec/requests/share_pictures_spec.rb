# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pictures drawn for shared pages" do
  include ActiveSupport::Testing::TimeHelpers

  let(:stock) { create(:stock, symbol: "NVDA", name: "NVIDIA Corporation") }
  let(:html) { response.parsed_body }

  def meta(name) = html.at("meta[property='#{name}'], meta[name='#{name}']")["content"]
  def size_of(png) = png.byteslice(16, 8).unpack("N2")
  def general_card(locale = "en") = Rails.public_path.join("share/site-#{locale}.png").binread

  before do
    travel_to(Date.new(2026, 12, 22))
    seed_closes(stock, from: Date.new(2025, 1, 2), to: Date.new(2026, 12, 21))
  end

  describe "a stock's page" do
    it "names its own picture, whose address moves with the last close", :aggregate_failures do
      get "/instruments/NVDA"

      address = "https://vantage-ledger.com/share-pictures/instruments/NVDA.png?v=1.20261221"
      expect([meta("og:image"), meta("twitter:image")]).to all(eq(address))
      expect([meta("og:image:width"), meta("og:image:height")]).to eq(%w[1200 630])
      expect(meta("og:image:alt")).to eq("NVIDIA Corporation: its closes over one year, with its change")
    end

    it "names the French picture on the French page" do
      get "/fr/instruments/NVDA"

      expect(meta("og:image")).to eq("https://vantage-ledger.com/fr/share-pictures/instruments/NVDA.png?v=1.20261221")
    end
  end

  describe "the picture" do
    let(:address) { "/share-pictures/instruments/NVDA.png?v=1.20261221" }

    it "is drawn once, then kept for a year by every cache", :aggregate_failures do
      allow(SharePictures::DrawService).to receive(:call).and_call_original

      2.times { get address }

      expect(response.media_type).to eq("image/png")
      expect(size_of(response.body)).to eq([1200, 630])
      expect(response.headers["Cache-Control"]).to eq("max-age=#{1.year.to_i}, public, immutable")
      expect(response.headers["Set-Cookie"]).to be_nil
      expect(response.headers["X-Robots-Tag"]).to be_nil
      expect(SharePictures::DrawService).to have_received(:call).once
    end

    it "sends an old or made-up version to the current address, without a copy of its own in any cache", :aggregate_failures do
      get "/share-pictures/instruments/NVDA.png?v=1.20270105"

      expect(response).to redirect_to("/share-pictures/instruments/NVDA.png?v=1.20261221")
      expect(response.headers["Cache-Control"]).to eq("max-age=600, public")
      expect(SharePicture.count).to eq(0)
    end

    %w[/share-pictures/instruments/NOPE.png?v=1.20261221 /share-pictures/instruments/nvda.png?v=1.20261221
       /share-pictures/compare/nvda-vs-nope.png /share-pictures/backtests/abc.png
       /share-pictures/what-happened-next/NVDA/falls-99-percent.png /share-pictures/drawdowns/ZZZZ.png
       /share-pictures/instruments/%00.png /share-pictures/compare/%00-vs-nvda.png].each do |path|
      it "draws nothing for #{path}, which has no page" do
        get path

        expect([response.status, SharePicture.count]).to eq([404, 0])
      end
    end

    context "with another picture being drawn" do
      it "sends the general card, for a short while only", :aggregate_failures do
        allow(SharePicture.connection).to receive(:select_value).and_call_original
        allow(SharePicture.connection).to receive(:select_value).with(/pg_try_advisory_xact_lock/).and_return(false)
        allow(SharePicture.connection).to receive(:select_value).with(/pg_advisory_xact_lock\(/).and_raise(ActiveRecord::LockWaitTimeout)

        get address

        expect(response.body).to eq(general_card)
        expect(response.headers["Cache-Control"]).to eq("max-age=600, public")
        expect(SharePicture.count).to eq(0)
      end
    end

    context "with a failure while drawing" do
      before { allow(SharePictures::DrawService).to receive(:call).and_raise(RuntimeError, "no room") }

      it "sends the general card and doesn't try again for an hour", :aggregate_failures do
        2.times { get "/fr#{address}" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to eq(general_card("fr"))
        expect(SharePictures::DrawService).to have_received(:call).once
      end
    end

    it "sends the arena's general card for a test that has nothing to draw" do
      backtest = create(:arena_backtest, :succeeded)
      get "/share-pictures/backtests/#{backtest.token}.png?v=1.#{backtest.finished_at.to_i}"

      expect(response.body).to eq(Rails.public_path.join("share/arena-en.png").binread)
    end
  end

  describe "a page kept out of search engines" do
    it "keeps its picture out too", :aggregate_failures do
      seed_closes(create(:stock, symbol: "LULU"), from: Date.new(2025, 1, 2), to: Date.new(2026, 12, 21))

      ["/share-pictures/compare/lulu-vs-nvda.png", "/share-pictures/what-happened-next/LULU/falls-10-percent-in-a-week.png"]
        .each do |path|
          get path
          expect(response.headers["X-Robots-Tag"]).to eq("noindex"), path
        end
    end
  end

  describe "a test's page" do
    let(:backtest) do
      create(:arena_backtest, :succeeded, name: "My secret plan", benchmark_return_pct: 20,
                                          benchmark: [["2025-03-03", 100_000.0], ["2025-03-28", 120_000.0]])
    end

    it "names the picture of the strategy beside simply holding, kept out of search engines", :aggregate_failures do
      get "/alpha-arena/backtests/#{backtest.token}"
      get meta("og:image").delete_prefix(SeoHelper::SITE_URL)

      expect(size_of(response.body)).to eq([1200, 630])
      expect(response.headers["X-Robots-Tag"]).to eq("noindex")
    end

    it "keeps the arena's card for a test with no benchmark to stand beside" do
      backtest.update!(benchmark: [], benchmark_return_pct: nil)
      get "/alpha-arena/backtests/#{backtest.token}"

      expect(meta("og:image")).to eq(SeoHelper.share_card_url("arena"))
    end
  end
end

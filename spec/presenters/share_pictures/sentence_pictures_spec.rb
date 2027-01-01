# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The pictures of a page's sentence" do
  let(:view) { ApplicationController.helpers }

  describe SharePictures::MarketEventPicture do
    let(:stock) { create(:stock, symbol: "NVDA", name: "NVIDIA Corporation") }

    before do
      sessions = (Date.new(2020, 1, 1)..).lazy.select(&:on_weekday?).first(300)
      seed_asset_values(stock, sessions) { |_date, i| { close: 100 + (i % 7), open: 100 } }
    end

    it "takes the answer on top of the page, as plain words", :aggregate_failures do
      page = MarketEvents::ShowPage.build(symbol: "NVDA", event: "falls-3-percent-in-a-day")
      card = described_class.find(symbol: "NVDA", event: "falls-3-percent-in-a-day").card(view)

      expect(card.title).to eq(view.market_event_title(stock, page.event))
      expect(card.sentence).to eq(Nokogiri::HTML5.fragment(view.market_event_answer(page)).text)
      expect(card.sentence).not_to include("<", "&")
      expect(card.dates).to eq("Closes from #{I18n.l(page.first_date, format: :session)} to #{I18n.l(page.as_of, format: :session)}")
    end

    it "has no address for an event we don't follow" do
      expect(described_class.find(symbol: "NVDA", event: "falls-99-percent")).to be_nil
    end
  end

  describe SharePictures::DrawdownPicture do
    before do
      closes = [100, 200, 90, 95, 100, 110, 150, 190, 100, 210, 105, 220]
      seed_asset_values(create(:stock, symbol: "NFLX"), closes.each_index.map { Date.new(2003, 3, 26) + it }) { |_d, i| { close: closes[i] } }
    end

    it "takes the summary on top of the page, in French too", :aggregate_failures do
      page = Drawdowns::ShowPage.build(symbol: "NFLX")
      card = I18n.with_locale(:fr) { described_class.find(symbol: "NFLX").card(view) }

      expect(card.title).to eq(I18n.t("drawdowns.title", name: page.name, locale: :fr))
      expect(card.sentence).to start_with(I18n.with_locale(:fr) { view.drawdown_count_text(page) })
    end
  end
end

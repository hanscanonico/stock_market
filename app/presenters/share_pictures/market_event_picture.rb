# frozen_string_literal: true

module SharePictures
  # The answer on top of "What happened next?".
  class MarketEventPicture < Picture
    attr_reader :asset, :event

    def self.find(symbol:, event:)
      asset = Asset.find_by(symbol: symbol.to_s)
      found = MarketEvent.find(event)
      new(asset: asset, event: found) if asset&.current_price_date && !asset.rate? && found
    end

    def initialize(asset:, event:)
      super()
      @asset = asset
      @event = event
    end

    def kind = "market_event"
    def subject = "#{asset.symbol}/#{event.to_param}"
    def route = :share_picture_market_event
    def path_params = { symbol: asset.symbol, event: event.to_param }
    def alt = I18n.t("share_pictures.sentence.alt")

    def card(view)
      page = MarketEvents::ShowPage.new(asset: asset, event: event)
      return unless page.answered?

      dates = I18n.t("share_pictures.closes", from: session(view, page.first_date), to: session(view, page.as_of))
      Card.new(title: view.market_event_title(asset, event), sentence: plain(view.market_event_answer(page)),
               dates: dates)
    end

    private

    def stamps = [asset.current_price_date.strftime("%Y%m%d")]
  end
end

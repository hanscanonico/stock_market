# frozen_string_literal: true

module SharePictures
  # The summary on top of a stock's falls of 30%.
  class DrawdownPicture < Picture
    attr_reader :stock, :asset

    def self.find(symbol:)
      stock = Drawdowns::ShowPage.find(symbol.to_s)
      asset = stock && Asset.find_by(symbol: stock.symbol)
      new(stock: stock, asset: asset) if asset&.current_price_date
    end

    def initialize(stock:, asset:)
      super()
      @stock = stock
      @asset = asset
    end

    def kind = "drawdown"
    def subject = stock.symbol
    def route = :share_picture_drawdown
    def path_params = { symbol: stock.symbol }
    def alt = I18n.t("share_pictures.sentence.alt")

    def card(view)
      page = Drawdowns::ShowPage.new(stock: stock)
      summary = [view.drawdown_count_text(page), view.drawdown_under_way_text(page), view.drawdown_recovery_text(page)]
      dates = I18n.t("share_pictures.closes", from: session(view, page.first_date), to: session(view, page.last_date))
      Card.new(title: I18n.t("drawdowns.title", name: page.name), sentence: plain(view.safe_join(summary.compact, " ")),
               dates: dates)
    rescue ActiveRecord::RecordNotFound
      nil
    end

    private

    def stamps = [asset.current_price_date.strftime("%Y%m%d")]
  end
end

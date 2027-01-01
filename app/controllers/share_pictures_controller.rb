# frozen_string_literal: true

# Not ApplicationController: allow_browser would answer 406 to a crawler with an old-looking user agent, and a
# cookie would keep Cloudflare from holding the picture.
class SharePicturesController < ActionController::API
  before_action -> { head :not_found if request.path_parameters.values.any? { it.include?("\0") } }
  around_action :switch_locale
  rescue_from ActiveRecord::RecordNotFound, with: -> { head :not_found }

  def instrument = serve(SharePictures::InstrumentPicture.find(symbol: params.expect(:symbol)))
  def comparison = serve(SharePictures::ComparisonPicture.find(slug: params.expect(:pair)))
  def backtest = serve(SharePictures::BacktestPicture.find(token: params.expect(:token)))

  def market_event
    serve(SharePictures::MarketEventPicture.find(symbol: params.expect(:symbol), event: params.expect(:event)))
  end

  def drawdown = serve(SharePictures::DrawdownPicture.find(symbol: params.expect(:symbol)))

  private

  def serve(picture)
    raise ActiveRecord::RecordNotFound unless picture

    response.headers["X-Robots-Tag"] = "noindex" unless picture.listed?
    return moved(picture) if params[:v] != picture.version

    served = fetch(picture)
    current = served&.current == true
    expires_in current ? 1.year : 10.minutes, public: true, immutable: current
    if served
      send_data served.png, type: "image/png", disposition: "inline"
    else
      send_file Rails.public_path.join("share/#{picture.fallback}-#{I18n.locale}.png"), type: "image/png",
                                                                                        disposition: "inline"
    end
  end

  # Made-up or old versions get no copy of their own in any cache.
  def moved(picture)
    expires_in 10.minutes, public: true
    redirect_to picture.path
  end

  def fetch(picture)
    SharePictures::FetchService.call(picture: picture, view: ApplicationController.helpers)
  rescue StandardError => e
    Rails.error.report(e, handled: true)
    nil
  end

  def switch_locale(&)
    I18n.with_locale(request.path_parameters[:locale] || I18n.default_locale, &)
  end
end

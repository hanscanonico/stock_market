# frozen_string_literal: true

# What a device shows of news that also leaves by email. Its title is the subject of that email.
class AlertNotification
  # Phones cut what comes after.
  LINES = 3

  class << self
    # Nil once they are all deleted. +prices+ are those of IndicatorAlertMailer.triggered.
    def of_prices(alerts)
      return if alerts.empty?

      build(alerts, title: helpers.price_alerts_subject(alerts), detail: helpers.price_alert_moment(alerts.first),
                    outcomes: alerts.map { |alert| helpers.price_alert_outcome(alert) })
    end

    def of_indicators(alerts, prices: [])
      return if alerts.empty?

      email = IndicatorAlerts::FiredEmail.build(alerts: alerts, prices: prices)
      build(alerts, title: helpers.alert_email_subject(email), detail: helpers.fired_alert_values(email.items.first),
                    outcomes: alerts.map { |alert| helpers.alert_condition_summary(alert) })
    end

    # +moves+ are those of WatchlistItem.moves_to_tell.
    def of_moves(moves)
      return if moves.empty?

      symbols = moves.map { |move| move[:asset].symbol }
      changes = moves.map { |move| helpers.signed_change(move[:change]) }
      { title: helpers.watchlist_moves_subject(moves), path: path_to(symbols, several: routes.watchlist_path),
        body: moves.one? ? price(moves.first, moves.first[:asset]) : listed(symbols, changes) }
    end

    # +prices+ as { follow id => { price:, at:, closes_at: } }. After the first close, this is no longer news.
    def of_upcoming_trades(follows, prices)
      return if follows.empty?

      trades = prices.values_at(*follows.map(&:id))
      news = follows.one? ? of_upcoming_trade(follows.first, trades.first) : list_of_trades(follows)
      caution = [I18n.t("push_notifications.can_change"), I18n.t("arena.follow_mailer.footer.hypothetical")].join(" ")
      { **news, body: "#{news[:body]}\n#{caution}", before: trades.pluck(:closes_at).min }
    end

    private

    def of_upcoming_trade(follow, trade)
      { title: follow.announcement, body: helpers.arena_announced_price(trade, follow.example.symbol),
        path: routes.arena_example_path(**follow.example.path_params, **LocalizedPath.url_options) }
    end

    def list_of_trades(follows)
      { title: I18n.t("arena.follow_mailer.upcoming.subject", count: follows.size), path: alerts_page,
        body: follows.first(LINES).map(&:announcement).join("\n") }
    end

    def price(news, asset)
      I18n.t("push_notifications.price", price: helpers.instrument_price(asset, news[:price]),
                                         time: helpers.live_quote_time(news[:at]))
    end

    def build(alerts, title:, detail:, outcomes:)
      symbols = alerts.map { |alert| alert.asset.symbol }
      { title: title, body: alerts.one? ? detail.upcase_first : listed(symbols, outcomes), path: path_to(symbols.uniq) }
    end

    def listed(symbols, outcomes)
      symbols.zip(outcomes).first(LINES).map { |line| line.join(I18n.t("arena.colon")) }.join("\n")
    end

    def path_to(symbols, several: alerts_page)
      return several if symbols.many?

      routes.instrument_path(symbol: symbols.first, **LocalizedPath.url_options)
    end

    def alerts_page = routes.indicator_alerts_path(member: true)
    def routes = Rails.application.routes.url_helpers
    def helpers = ApplicationController.helpers
  end
end

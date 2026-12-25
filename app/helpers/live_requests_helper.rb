# frozen_string_literal: true

module LiveRequestsHelper
  ASKED_AGAIN_ON = %w[
    visibilitychange@document live-pause:change@window storage@window online@window offline@window
  ].freeze
  ACTIONS = [*ASKED_AGAIN_ON.map { |event| "#{event}->live-quotes#resume" },
             "live-quotes:stopped->stopped-prices#tell"].join(" ").freeze

  # A stream replaces what is in this element and never the element, so its controllers go on.
  def live_quotes_attributes(id, url, **data)
    return {} unless LiveQuotes::Board.enabled?

    { id: id, data: { controller: "live-quotes stopped-prices", live_quotes_url_value: url, **data,
                      stopped_prices_word_value: t("live_quotes.status.stopped"),
                      stopped_prices_sentence_value: t("live_quotes.stopped"), action: ACTIONS } }
  end
end

# frozen_string_literal: true

module RsiStatesHelper
  def article_rsi_states(*symbols)
    states = Articles::RsiStates.build(symbols: symbols)
    article_data_block("rsi_states", (states if states.markets.any?))
  end

  def live_rsi_attributes(states)
    live_quotes_attributes("live_rsi", live_rsi_path(symbols: states.list.symbols.join(",")))
  end

  def article_rsi_now(value)
    t("articles.data.rsi_states.now", value: article_number(value, precision: 1)) if value
  end
end

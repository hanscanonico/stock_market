# frozen_string_literal: true

module WatchlistsHelper
  SYMBOLS_IN_SUBJECT = 3

  def watchlist_move_options
    choices = User::WATCHLIST_MOVES.map { |percent| [t("watchlist.moves.choice", percent: percent), percent] }
    [[t("watchlist.moves.never"), ""], *choices]
  end

  def watchlist_moves_subject(moves)
    symbols = moves.map { |move| move[:asset].symbol }
    listed = "#{symbols.first(SYMBOLS_IN_SUBJECT).join(', ')}#{'…' if symbols.size > SYMBOLS_IN_SUBJECT}"
    t("watchlist_mailer.moves.subject", count: moves.size, symbols: listed, change: signed_change(moves.first[:change]))
  end

  def watchlist_move_line(move)
    t("watchlist_mailer.moves.line", price: instrument_price(move[:asset], move[:price]),
                                     change: signed_change(move[:change]), time: live_quote_time(move[:at]))
  end
end

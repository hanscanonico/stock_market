# frozen_string_literal: true

module ArenaFollowsHelper
  def arena_follow_note(follow)
    return t("arena.follows.following") unless follow.paused?

    t("arena.follows.paused", count: Entitlement::FREE_ARENA_FOLLOWS)
  end

  # What a followed strategy holds, or why its emails stopped; nil while its test has no result.
  def arena_follow_state(follow)
    return arena_follow_note(follow) if follow.paused?

    follow.stance&.then { |stance| arena_stance(stance) }
  end

  def arena_announced_price(trade, symbol)
    price = instrument_price(Asset.find_by_symbol(symbol), trade[:price])
    t("arena.follow_mailer.upcoming.price", price: price, time: live_quote_time(trade[:at]))
  end
end

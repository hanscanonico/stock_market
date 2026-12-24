# frozen_string_literal: true

module ArenaCompareHelper
  def arena_compare_answer(page)
    names = page.templates.map(&:name)
    names.reverse! if page.leader == 1
    shares = page.shares.sort.reverse.map { |share| arena_share(share) }
    t(page.level? ? "level" : "ahead", scope: "arena.compare.answer", stocks: arena_count(page.stocks),
                                       leader: names.first, other: names.last, share: shares.first,
                                       less: shares.last, holding: arena_share(page.holding_ahead_pct))
  end

  def arena_compare_value(value, unit)
    return "—" if value.nil?

    case unit
    when :money then arena_money(value)
    when :drop then arena_pct(value)
    when :count then arena_count(value.round)
    else arena_share(value)
    end
  end

  # When it buys and when it sells, without the list it can choose from.
  def arena_template_rules(template)
    rulebook = Arena::Rulebook.build(template.config)
    [arena_buy_sentence(rulebook), arena_sell_sentence(rulebook)]
  end
end

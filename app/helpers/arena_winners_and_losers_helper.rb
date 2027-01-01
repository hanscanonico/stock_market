# frozen_string_literal: true

module ArenaWinnersAndLosersHelper
  WINNERS_SCOPE = "arena.claude.winners_and_losers"

  def arena_sales_found(sales)
    row = sales.headline
    return t(:few, scope: WINNERS_SCOPE, min: Arena::WinnersAndLosers::ENOUGH_POSITIONS) if row.nil?

    order = %i[same level reverse][(row.losers_pct.round <=> row.winners_pct.round) + 1]
    who = sales.together ? t(:together_who, scope: WINNERS_SCOPE) : arena_model_name(row.group)
    t("found.#{order}", scope: WINNERS_SCOPE, who: who, winners: arena_share(row.winners_pct),
                        losers: arena_share(row.losers_pct))
  end

  # The rows of bars: people, the versions together, each version, then each rule.
  def arena_sales_rows(sales)
    [Arena::WinnersAndLosers::PEOPLE, *sales.together, *sales.versions, *sales.rules]
  end

  # [name, what it is], the second nil for a model version.
  def arena_sales_name(sales, row)
    case row.group
    when Arena::WinnersAndLosers::PEOPLE.group
      [t(:people, scope: WINNERS_SCOPE), t(:people_about, scope: WINNERS_SCOPE)]
    when nil
      [t(:together, scope: WINNERS_SCOPE), sales.ready.map { |one| arena_model_name(one.group) }.to_sentence]
    when *Arena::WinnersAndLosersService::RULES
      [Arena::StrategyRegistry.fetch(row.group).label, t("arena.claude.choices.proposes.#{row.group}")]
    else [arena_model_name(row.group), nil]
    end
  end

  # [side, the bar's length in %, the share written out] for the winners, then the losers.
  def arena_sales_bars(row)
    [[:winners, row.winners_pct, row.winners_sold, row.winners], [:losers, row.losers_pct, row.losers_sold, row.losers]]
      .map { |side, pct, part, whole| [side, pct.to_f.round(1), arena_sales_share(pct, part, whole)] }
  end

  def arena_sales_share(pct, part, whole)
    return "—" if pct.nil?

    t(:share, scope: WINNERS_SCOPE, share: arena_share(pct), count: arena_count(part), total: arena_count(whole))
  end

  def arena_sales_too_few(row)
    min = Arena::WinnersAndLosers::ENOUGH_POSITIONS
    return t(:too_few, scope: WINNERS_SCOPE, count: arena_count(row.positions), min: min) if row.positions < min

    t(row.winners.zero? ? :no_winners : :no_losers, scope: WINNERS_SCOPE)
  end

  def arena_sales_band(band)
    key, from, to = band.label
    t("how.#{key}", scope: WINNERS_SCOPE, from: arena_share(from), to: (arena_share(to) if to))
  end

  def arena_sales_paid(paid)
    return t("paid.none", scope: WINNERS_SCOPE) if paid.nil?

    range = { days: arena_count(paid.days), blocks: arena_count(paid.blocks), low: arena_decimal(paid.low.round(1), 1),
              high: arena_tenths_points(paid.high) }
    sentences = if paid.kind == :likely
                  [arena_sales_finding(paid), t("paid.likely", scope: WINNERS_SCOPE, **range)]
                else
                  [arena_sales_too_early(paid), arena_sales_finding(paid), arena_sales_drawn(paid, range)]
                end
    sentences.compact.join(" ")
  end

  private

  # Under six blocks a range says nothing: too few to redraw.
  def arena_sales_drawn(paid, range)
    t("paid.range", scope: WINNERS_SCOPE, **range) if paid.blocks >= Arena::DrawnDays::ENOUGH
  end

  def arena_sales_too_early(paid)
    t("paid.#{paid.kind}", scope: WINNERS_SCOPE, from: l(paid.first_on, format: :long),
                           to: l(paid.last_on, format: :long))
  end

  def arena_sales_finding(paid)
    mean = paid.mean.round(1)
    key = { 1 => :better, -1 => :worse, 0 => :even }.fetch(mean <=> 0)
    t("paid.#{key}", scope: WINNERS_SCOPE, points: arena_tenths_points(mean.abs))
  end
end

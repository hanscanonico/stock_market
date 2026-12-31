# frozen_string_literal: true

module ThenAndNowHelper
  LIMITS = { short: ThenAndNow::LineupService::FEWEST_COMPARED, long: ThenAndNow::LineupService::MOST_COMPARED }.freeze

  def then_and_now_title(pair)
    return t("then_and_now.pairs.#{pair.ready.key}.title") if pair.ready

    newer, older = [pair.newer, pair.older].map { sessions_day(it.dates.first) }
    t("then_and_now.own.title_of", name: pair.newer_asset.processed_name, newer: newer, older: older)
  end

  # What the legend and the table call each line.
  def then_and_now_line_name(pair, side)
    return t("then_and_now.pairs.#{pair.ready.key}.#{side}") if pair.ready

    t("then_and_now.pair.since", date: l(pair.public_send(side).dates.first, format: :session))
  end

  def then_and_now_closes(pair)
    names = [pair.newer_asset, pair.older_asset].uniq.map(&:processed_name).to_sentence
    t("then_and_now.pair.closes", names: names, date: sessions_day(pair.last_date))
  end

  def then_and_now_headline(pair)
    return then_and_now_top_headline(pair) if pair.top?

    t("then_and_now.pair.headline",
      sessions: sessions_count(pair.compared),
      newer_start: then_and_now_start(pair, :newer), newer_name: then_and_now_name(pair.newer_asset),
      newer_move: then_and_now_move(pair.newer_change, :at),
      older_start: then_and_now_start(pair, :older), older_name: then_and_now_older_name(pair),
      older_move: then_and_now_move(pair.older_change, :at)).upcase_first
  end

  # What the older line did after the session the newer one has reached.
  def then_and_now_after(pair)
    legs = pair.legs
    texts = legs.each_with_index.map do |leg, index|
      key = pair.shortened? ? then_and_now_kept_leg(leg, legs) : then_and_now_leg(leg, index)
      t("then_and_now.pair.legs.#{key}", **then_and_now_leg_values(pair, leg))
    end
    texts << t("then_and_now.pair.legs.end", **then_and_now_leg_values(pair, pair.end_row)) if pair.end_row
    safe_join(texts, " ")
  end

  def then_and_now_move(change, tense)
    direction = { 1 => :up, -1 => :down, 0 => :flat }.fetch(change.round <=> 0)
    t("then_and_now.moves.#{tense}.#{direction}", change: article_percent(change.abs, signed: false, precision: 0))
  end

  def then_and_now_likeness(value) = grouped_number(value, precision: 2)

  # Of each point: % across, and the session with the change of each line that reaches it, in one text.
  def then_and_now_readings(pair, chart)
    names = %i[newer older].map { |side| then_and_now_line_name(pair, side) }
    chart.readings.map do |reading|
      changes = names.zip([reading.newer, reading.older]).filter_map do |name, change|
        "#{name} #{article_percent(change, precision: 0)}" if change
      end
      [reading.across, 0,
       [t("then_and_now.chart.session", count: sessions_count(reading.session)), *changes].join(" · ")]
    end
  end

  def then_and_now_chart_names(chart) = chart.names.map { |session, across| [sessions_count(session), across] }

  def then_and_now_level(value) = article_percent(value, precision: 0)

  # The rise of each line beside the likeness, which only sees their shapes.
  def then_and_now_size(pair)
    newer, older = %i[newer older].map { |side| then_and_now_line_name(pair, side) }
    t("then_and_now.likeness.size", newer: newer, newer_move: then_and_now_move(pair.newer_change, :over),
                                    older: older, older_move: then_and_now_move(pair.older_change, :over))
  end

  def then_and_now_without_likeness(pair)
    t("then_and_now.likeness.none.#{pair.without_likeness}",
      count: sessions_count(LIMITS.fetch(pair.without_likeness, 0)), sessions: sessions_count(pair.compared))
  end

  def then_and_now_months(pair)
    if pair.months_state == :unlike
      return t("then_and_now.months.unlike", least: then_and_now_likeness(ThenAndNow::LineupService::LEAST_COUNTED))
    end

    months = pair.months
    counted = t("then_and_now.months.count", sessions: sessions_count(pair.compared),
                                             first: sessions_day(months.first_date),
                                             older: then_and_now_line_name(pair, :older),
                                             alike: sessions_count(months.alike), months: sessions_count(months.months),
                                             likeness: then_and_now_likeness(pair.likeness))
    pair.months_state == :some ? "#{counted} #{t('then_and_now.months.spells', count: months.spells.size)}" : counted
  end

  def then_and_now_row_name(row)
    return sessions_count(row.session) unless row.kind

    t("then_and_now.table.#{row.kind}", count: sessions_count(row.session), date: sessions_day(row.date))
  end

  def then_and_now_spell_after(spell)
    return t("then_and_now.months.none_yet") unless spell.followed?

    t("then_and_now.months.rises", rises: spell.after.rises, total: spell.after.total)
  end

  def then_and_now_year_later(pair)
    alike = pair.months.after_alike
    any = pair.months.after_any
    t("then_and_now.months.after",
      name: then_and_now_name(pair.newer_asset), share: rise_share_text(alike), rises: alike.rises, total: alike.total,
      any_share: rise_share_text(any), any_rises: any.rises, any_total: any.total).upcase_first
  end

  def then_and_now_problem(page)
    t("then_and_now.problems.#{page.problem}", symbol: page.question.symbol,
                                               name: page.question.asset&.processed_name,
                                               date: page.refusal&.date&.then { sessions_day(it) },
                                               count: ThenAndNow::LineupService::FEWEST_DRAWN)
  end

  private

  def then_and_now_leg(leg, index)
    return "rise_#{leg.below_top ? 'first_below' : 'first'}" if leg.kind == :peak && index.zero?
    return "rise_later" if leg.kind == :peak

    "#{leg.made_up ? 'fall' : 'fall_open'}_#{index.zero? ? 'first' : 'later'}"
  end

  # Past the legs told in full, the deepest fall and the last one not made up.
  def then_and_now_kept_leg(leg, legs)
    deepest = legs.max_by(&:drop)
    return leg.made_up ? "deepest" : "deepest_open" if leg == deepest

    "last_open"
  end

  def then_and_now_leg_values(pair, leg)
    high = if leg.below_top
             t("then_and_now.pair.legs.high_since", session: sessions_count(pair.compared))
           else
             t("then_and_now.pair.legs.high")
           end
    { count: leg.session - pair.compared, more: sessions_count(leg.session - pair.compared),
      sessions: sessions_count(leg.session), date: sessions_day(leg.date), high: high,
      change: article_percent(leg.older, precision: 0),
      drop: leg.drop && article_percent(leg.drop, signed: false, precision: 0) }
  end

  def then_and_now_top_headline(pair)
    t("then_and_now.pair.headline_top", sessions: sessions_count(pair.compared), date: sessions_day(pair.last_date),
                                        name: then_and_now_name(pair.newer_asset), top: sessions_day(pair.older_date),
                                        newer_move: then_and_now_move(pair.newer_change, :over),
                                        older_move: then_and_now_move(pair.older_change, :over)).upcase_first
  end

  def then_and_now_start(pair, side)
    return t("then_and_now.pairs.#{pair.ready.key}.#{side}_start") if pair.ready

    t("then_and_now.pair.on_date", date: sessions_day(pair.public_send(side).dates.first))
  end

  # A pronoun for the same asset where the language allows one.
  def then_and_now_older_name(pair)
    name = then_and_now_name(pair.older_asset)
    pair.same_asset? ? t("then_and_now.pair.it", name: name) : name
  end

  # A company's name rather than its ticker, where the symbol file gives no name for a sentence.
  def then_and_now_name(asset) = Asset.name_in_text(asset.symbol) || asset.processed_name

  def sessions_count(value) = grouped_number(value, precision: 0)
  def rise_share_text(outcome) = article_percent(outcome.rise_share, signed: false, precision: 0)
  def sessions_day(date) = l(date, format: :long)
end

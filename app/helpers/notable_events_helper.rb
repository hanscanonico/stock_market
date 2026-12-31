# frozen_string_literal: true

# The sentences of the email of notable events. "What followed" is the sentence of the page that the email links to.
module NotableEventsHelper
  SEARCH_URL = "https://x.com/search"
  SEARCHES = {
    "cross" => '"%<name>s" ("death cross" OR "golden cross")', "correction" => '"%<name>s" correction',
    "bear_market" => '"%<name>s" "bear market"', "record" => '"%<name>s" record',
    "extreme_day" => '"%<name>s" day', "streak" => '"%<name>s" streak', "arena_round" => "Claude trading",
    "period_end" => '"S&P 500" stocks'
  }.freeze

  # The page's sentence starts with the death crosses: a golden cross's email puts its own figures first.
  CROSS_YEAR_AFTER = { "death" => "average_crosses.year_after", "golden" => "notable_events.golden_year_after" }.freeze

  def notable_event_title(story)
    t("notable_events.titles.#{story.kind}.#{notable_event_variant(story)}", name: story.index&.name,
                                                                             **notable_event_period(story))
  end

  def notable_event_fact(story)
    t("notable_events.facts.#{story.kind}.#{notable_event_variant(story)}",
      name: story.name, date: notable_event_date(story.occurred_on), **notable_event_values(story),
      **notable_event_period(story))
  end

  def notable_event_followed(story)
    case story.kind
    when "cross" then cross_year_after_text(story.index.outcomes, key: CROSS_YEAR_AFTER[story.variant])
    when "correction" then correction_year_after_text(story.index)
    when "bear_market" then bear_market_headline_text(story.index)
    when "record" then record_answer_text(story.index)
    when "extreme_day" then extreme_past_year_text(story.index)
    when "period_end" then market_headlines(story.facts.symbolize_keys)
    end
  end

  # In English, for a post on X.
  def notable_event_draft(story)
    I18n.with_locale(:en) { [notable_event_fact(story), notable_event_followed(story)].compact.join(" ") }
  end

  def notable_event_search_url(story)
    words = format(SEARCHES.fetch(story.kind), name: story.index&.name)
    "#{SEARCH_URL}?#{{ q: "#{words} since:#{story.occurred_on.iso8601}", f: 'live' }.to_query}"
  end

  private

  # French writes "d'avril", "d'octobre".
  def notable_event_variant(story)
    return story.variant unless story.variant == "month"

    month = l(Date.strptime(story.event.subject, "%Y-%m"), format: "%B")
    month.match?(Assets::ShowPage::ELIDING_INITIAL) ? "month_elided" : "month"
  end

  def notable_event_date(date) = l(date, format: :session)

  def notable_event_values(story)
    facts = story.facts
    dates = facts.slice("previous_on", "high_on").to_h do |key, date|
      [key.delete_suffix("_on").to_sym, notable_event_date(Date.iso8601(date))]
    end
    { since: (t("notable_events.since", date: dates[:previous]) if dates[:previous]), **dates,
      **notable_event_figures(story) }
  end

  def notable_event_figures(story)
    facts = story.facts
    case story.kind
    when "extreme_day"
      { change: article_percent(facts["change"].abs, signed: false),
        rank: (t("notable_events.rank.#{story.variant}", year: story.index.first_date.year) if facts["rank"]) }
    when "arena_round"
      { model: Arena::StrategyRegistry.label_for(facts["strategy_key"]), agents: facts["agents"],
        round: t("notable_events.rounds.#{facts['horizon']}"), return: article_percent(facts["return_pct"]),
        benchmark: article_percent(facts["benchmark_return_pct"]) }
    else {}
    end
  end

  def notable_event_period(story)
    return {} unless story.kind == "period_end"

    month = Date.strptime(story.event.subject, "%Y-%m")
    period = case story.variant
             when "year" then month.year
             when "quarter" then t("quarters.name", number: month.month / 3, year: month.year)
             else l(month, format: "%B %Y")
             end
    { period: period }
  end
end

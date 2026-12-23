# frozen_string_literal: true

module ArenaFeedHelper
  # Permanent, unlike an address: a reader shows an entry again if its id changes.
  def arena_feed_id(name)
    "tag:#{URI(SeoHelper::SITE_URL).host},2026:alpha-arena/#{I18n.locale}/#{name}"
  end

  # For the page's head, where feed readers look for it.
  def arena_feed_discovery
    content_for(:head) { auto_discovery_link_tag(:atom, arena_feed_url, title: t("arena.feed.title")) }
  end

  def arena_feed_decisions(day)
    safe_join(day.decisions.flat_map do |page, decision|
      [tag.h3(link_to(page.title, alpha_arena_agent_url(page.agent.slug))), *arena_feed_decision(page, decision)]
    end)
  end

  def arena_feed_result(round)
    late = t("arena.results.closed_late_long", date: arena_date(round.ends_on)) if round.closed_late?
    safe_join([arena_result_summary(round), late].compact.map { |text| tag.p(text) })
  end

  private

  def arena_feed_decision(page, decision)
    return [tag.p(t("arena.agent.decisions.failed_note"))] unless decision.status_succeeded?

    [tag.p(arena_decided_trades(page.trades_after(decision), only_path: false)), tag.p(decision.rationale, lang: "en")]
  end
end

# frozen_string_literal: true

id = arena_feed_id("results/#{entry.horizon}/#{entry.ends_on.iso8601}")
url = arena_result_url(entry.horizon.dasherize, entry.ends_on.iso8601)

feed.entry(entry, id: id, url: url, updated: entry.updated_at) do |item|
  item.title(t("arena.results.seo.round_title", horizon: t("arena.horizons.#{entry.horizon}"),
                                                period: arena_period(entry)))
  item.content(tag.p(arena_result_summary(entry)), type: "html")
end

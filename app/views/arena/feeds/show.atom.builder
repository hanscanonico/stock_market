# frozen_string_literal: true

atom_feed(language: I18n.locale, id: arena_feed_id("feed"), root_url: alpha_arena_url, url: arena_feed_url) do |feed|
  feed.title(t("arena.feed.title"))
  feed.subtitle(t("arena.hypothetical"))
  feed.updated(@feed.updated_at || Time.current)
  feed.author { |author| author.name(SeoHelper::SITE_NAME) }

  @feed.entries.each do |entry|
    render partial: (entry.is_a?(Arena::Feed::Day) ? "day" : "round"), locals: { feed: feed, entry: entry }
  end
end

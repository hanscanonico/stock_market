# frozen_string_literal: true

feed.entry(entry, id: arena_feed_id("claude/#{entry.date.iso8601}"), url: arena_claude_url(anchor: "decisions"),
                  updated: entry.updated_at) do |item|
  item.title(t("arena.feed.day", date: arena_date(entry.date)))
  item.content(arena_feed_decisions(entry), type: "html")
end

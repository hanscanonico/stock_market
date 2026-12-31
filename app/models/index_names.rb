# frozen_string_literal: true

# Keeps "S&P 500" on one line of a heading, in rendered HTML.
module IndexNames
  HEADINGS = %r{<h([1-3])\b.*?</h\1>}m
  # A tag, whose quoted attributes may hold a ">", or the text up to the next one.
  TAGS_AND_TEXTS = /<(?:"[^"]*"|'[^']*'|[^'">])*>|[^<]+/
  NAMES = /\b(?:S&amp;P \d+|CAC \d+|Nasdaq \d+|Dow Jones|MSCI World)\b/

  def self.hold(html)
    html.gsub(HEADINGS) { |heading| heading.gsub(TAGS_AND_TEXTS) { |part| part.start_with?("<") ? part : wrap(part) } }
  end

  def self.wrap(text) = text.gsub(NAMES) { %(<span class="nowrap">#{it}</span>) }
  private_class_method :wrap
end

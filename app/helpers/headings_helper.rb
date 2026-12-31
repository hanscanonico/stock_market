# frozen_string_literal: true

module HeadingsHelper
  HEADINGS = %r{<h([1-3])\b.*?</h\1>}m
  TEXTS = />[^<]+/
  # As written in HTML.
  INDEX_NAMES = /\b(?:S&amp;P|CAC|Nasdaq) \d+/

  # +page+ is rendered HTML, already escaped: no line of a heading ends inside the name of an index.
  def whole_index_names(page)
    ActiveSupport::SafeBuffer.new(page.to_str.gsub(HEADINGS) { |heading| heading.gsub(TEXTS) { hold_names(it) } })
  end

  private

  def hold_names(text) = text.gsub(INDEX_NAMES) { %(<span class="nowrap">#{it}</span>) }
end

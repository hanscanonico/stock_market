# frozen_string_literal: true

# A name a visitor types and others read: one line of plain text, without anything that looks like a link.
module PlainName
  # Control characters, line breaks and changes of writing direction, which could disguise a name.
  UNDISPLAYABLE = /[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/
  LINK = %r{://|www\.|[\p{L}\d-]\.[a-z]{2,}\b}i

  def self.clean(text) = text.to_s.scrub("").gsub(UNDISPLAYABLE, " ").squish
  def self.link?(text) = text.to_s.match?(LINK)
end

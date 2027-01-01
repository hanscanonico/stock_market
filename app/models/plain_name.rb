# frozen_string_literal: true

# A name a visitor types and others read: one line of plain text, without anything that looks like a link.
module PlainName
  # Control characters, line breaks, changes of writing direction and blank fillers, which could disguise a name.
  UNDISPLAYABLE = /[\p{Cc}\p{Cf}\p{Zl}\p{Zp}\u115F\u1160\u2800\u3164\uFFA0]/
  PILED_ACCENTS = /(?<=\p{M}{2})\p{M}+/
  # A domain is written in one case, with any of the dots that browsers read as one; "Mr.Smith" is a name.
  LINK = %r{://|(?i:www)[.。．｡]|[\p{L}\d-][.。．｡](?:[a-z]{2,}|[A-Z]{2,})\b}

  def self.clean(text) = text.to_s.scrub("").gsub(UNDISPLAYABLE, " ").gsub(PILED_ACCENTS, "").squish
  def self.link?(text) = text.to_s.match?(LINK)
end

# frozen_string_literal: true

# French puts a space before "?" or "%" and inside "60 000". Written as a plain space, it lets a line start with them.
module FrenchSpacing
  NO_BREAK_SPACE = "\u00A0"
  BEFORE_A_SIGN = / (?=[?!:;»])/
  AFTER_AN_OPENING_QUOTE = /(?<=«) /
  BEFORE_A_UNIT = /(?<=\d| en) (?=[%€$](?![A-Z]))/
  INSIDE_A_NUMBER = /(?<=\d)(?<!\d{4}) (?=\d{3}(?!\d))/
  PLAIN_SPACES = Regexp.union(BEFORE_A_SIGN, AFTER_AN_OPENING_QUOTE, BEFORE_A_UNIT, INSIDE_A_NUMBER)

  def self.keep(text) = I18n.locale == :fr ? text.gsub(PLAIN_SPACES, NO_BREAK_SPACE) : text
end

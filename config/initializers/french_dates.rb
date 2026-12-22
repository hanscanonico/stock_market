# frozen_string_literal: true

# French writes the first of a month "1er mars", which strftime has no directive for.
module FrenchFirstOfMonth
  protected

  def translate_localization_format(locale, object, format, options)
    written = super
    locale.to_sym == :fr && object.mday == 1 ? written.gsub("%-d", "1er") : written
  end
end

I18n::Backend::Simple.prepend(FrenchFirstOfMonth)

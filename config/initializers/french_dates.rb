# frozen_string_literal: true

# French writes the first of a month "1er mars", which strftime has no directive for.
module FrenchFirstOfMonth
  # The month is a name already here: I18n puts it in before strftime runs.
  DAY_BEFORE_MONTH_NAME = /%-d(?=[[:space:]]\p{L})/

  protected

  def translate_localization_format(locale, object, format, options)
    written = super
    locale.to_sym == :fr && object.mday == 1 ? written.sub(DAY_BEFORE_MONTH_NAME, "1er") : written
  end
end

I18n::Backend::Simple.prepend(FrenchFirstOfMonth)

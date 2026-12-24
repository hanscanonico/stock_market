# frozen_string_literal: true

# Every French text gets its no-break spaces as it is loaded, so the locale files can be written with plain ones.
module FrenchSpacedTranslations
  def store_translations(locale, data, options = I18n::EMPTY_HASH)
    super(locale, locale.to_sym == :fr ? FrenchSpacing.write(data) : data, options)
  end
end

I18n::Backend::Simple.prepend(FrenchSpacedTranslations)

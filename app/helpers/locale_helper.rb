# frozen_string_literal: true

module LocaleHelper
  OG_LOCALES = { en: "en_US", fr: "fr_FR" }.freeze

  def localized_route?
    request.route_uri_pattern.to_s.include?(":locale)")
  end

  def alternate_locale
    (I18n.available_locales - [I18n.locale]).first
  end

  def alternate_locale_path
    [LocalizedPath.for(request.path, alternate_locale), request.query_string.presence].compact.join("?")
  end
end

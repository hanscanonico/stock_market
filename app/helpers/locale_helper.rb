# frozen_string_literal: true

module LocaleHelper
  OG_LOCALES = { en: "en_US", fr: "fr_FR" }.freeze

  def localized_route?
    LocalizedPath.route?(request)
  end

  def alternate_locale
    (I18n.available_locales - [I18n.locale]).first
  end

  # A page whose twin lives at another slug provides it through set_seo(alternates:).
  def alternate_locale_path
    return content_for(:alternate_locale_path) if content_for?(:alternate_locale_path)

    path, query = request.original_fullpath.split("?", 2)
    [LocalizedPath.for(path.squeeze("/"), alternate_locale), query.presence].compact.join("?")
  end

  # On the page a visitor arrives on only: after it, they have seen the link and chose to read on.
  def language_bar?
    return false if user_signed_in? || private_link? || controller.url_from(request.referer)

    visit_locale.to_s == alternate_locale.to_s
  end

  # The footer is drawn once, while a frame can change the address. A twin at another slug takes no query.
  def alternate_locale_data
    return {} if content_for?(:alternate_locale_path)

    { controller: "language-link", action: "turbo:load@document->language-link#follow" }
  end
end

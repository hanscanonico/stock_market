# frozen_string_literal: true

module LocalizedPath
  PREFIX = %r{\A/fr(?=/|\z)} # keep in sync with the (:locale) scope in config/routes.rb

  # Every url_options needs the locale key, or positional args (instrument_path(symbol)) bind to :locale.
  def self.url_options
    { path_params: { locale: (I18n.locale.to_s unless I18n.locale == I18n.default_locale) } }
  end

  def self.route?(request)
    request.route_uri_pattern.to_s.include?(":locale)")
  end

  def self.locale(path)
    path.match?(PREFIX) ? :fr : I18n.default_locale
  end

  def self.for(path, locale)
    english_path = path.sub(PREFIX, "").presence || "/"
    return english_path if locale.to_sym == I18n.default_locale

    "/#{locale}#{english_path.delete_suffix('/')}"
  end

  def self.alternates(path, base_url)
    hrefs = I18n.available_locales.to_h { |locale| [locale.to_s, URI.join(base_url, self.for(path, locale)).to_s] }
    hrefs.merge("x-default" => hrefs.fetch(I18n.default_locale.to_s))
  end
end

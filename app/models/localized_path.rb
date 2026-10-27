# frozen_string_literal: true

module LocalizedPath
  PREFIX = %r{\A/fr(?=/|\z)} # keep in sync with the (:locale) scope in config/routes.rb

  # Every url_options needs the locale key, or positional args (instrument_path(symbol)) bind to :locale.
  def self.url_options
    { path_params: { locale: (I18n.locale.to_s unless I18n.locale == I18n.default_locale) } }
  end

  def self.for(path, locale)
    english_path = path.sub(PREFIX, "").presence || "/"
    return english_path if locale.to_sym == I18n.default_locale

    "/#{locale}#{english_path.delete_suffix('/')}"
  end
end

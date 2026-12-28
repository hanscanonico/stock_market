# frozen_string_literal: true

# How a phone or a computer installs the site: its name, its icon and the page it opens on.
class WebManifestsController < ActionController::API
  # --paper-soft and --paper in 00-tokens-brand.css.
  NAVBAR = "#FFFEFA"
  PAGE = "#F2EFE8"
  ICONS = [
    { src: "/icon-192.png", sizes: "192x192", type: "image/png" },
    { src: SeoHelper::LOGO_PATH, sizes: "512x512", type: "image/png" },
    { src: "/icon-maskable.png", sizes: "512x512", type: "image/png", purpose: "maskable" }
  ].freeze

  def show
    expires_in 1.hour, public: true
    I18n.with_locale(request.path_parameters[:locale] || I18n.default_locale) do
      render json: manifest, content_type: "application/manifest+json"
    end
  end

  private

  # One +id+ for both languages, or each would install its own copy.
  def manifest
    { id: "/", name: SeoHelper::SITE_NAME, lang: I18n.locale, scope: "/", display: "standalone",
      start_url: current_markets_path(from: "home-screen"), theme_color: NAVBAR, background_color: PAGE, icons: ICONS,
      shortcuts: [shortcut("nav.movers", movers_path), shortcut("nav.all_prices", instruments_path)] }
  end

  def shortcut(name, path) = { name: I18n.t(name), url: path }
  def default_url_options = LocalizedPath.url_options
end

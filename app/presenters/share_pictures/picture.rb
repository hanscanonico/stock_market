# frozen_string_literal: true

module SharePictures
  # What a page's picture shows and where it is. Its address moves with +version+, since caches keep a file a year.
  class Picture
    DRAWING = 1 # raise it when the drawing changes

    def version = [DRAWING, *stamps].join(".")

    def path
      locale = LocalizedPath.url_options[:path_params]
      Rails.application.routes.url_helpers.public_send(:"#{route}_path", **path_params, v: version, **locale)
    end

    def fallback = "site"
    def listed? = true

    # Nil when there is nothing to draw: the page's general card goes out instead.
    def card(_view) = raise NotImplementedError

    private

    def session(view, date) = view.l(date, format: :session)

    # A sentence of the page as plain words: the drawing escapes them itself.
    def plain(html) = Nokogiri::HTML5.fragment(html.to_s).text

    def figure(view, label, change, color: nil, precision: 1)
      Card::Figure.new(label: label, value: view.article_percent(change, precision: precision),
                       tone: view.change_direction(change.round(precision)), color: color)
    end
  end
end

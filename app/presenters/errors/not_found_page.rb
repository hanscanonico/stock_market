# frozen_string_literal: true

module Errors
  class NotFoundPage
    INSTRUMENT_PATH = %r{\A/instruments/(?<symbol>[^/]+)\z}
    SUGGESTIONS = 5

    attr_reader :path

    def self.build(path:)
      new(path: path)
    end

    def initialize(path:)
      @path = LocalizedPath.for(path, I18n.default_locale)
    end

    def symbol
      return @symbol if defined?(@symbol)

      @symbol = Rack::Utils.unescape_path(@path[INSTRUMENT_PATH, :symbol].to_s).scrub("").tr("\0", "").presence
    end

    def suggestions
      @suggestions ||= symbol ? Asset.search(symbol).order(:symbol).limit(SUGGESTIONS).to_a : []
    end
  end
end

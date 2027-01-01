# frozen_string_literal: true

module SharePictures
  # The kept picture, or one drawn now if nothing else is being drawn: docs/adr/0070-share-pictures.md.
  # Nil when neither: the page's general card goes out instead.
  class FetchService
    include Callable

    # +current+ is false for a picture of older figures, kept while a new one can't be drawn.
    Served = Data.define(:png, :current)

    DRAWS_PER_MINUTE = 20
    LOCK = Zlib.crc32("share_pictures") # one drawing at a time, across Puma's threads and every process

    def initialize(picture:, view:)
      @picture = picture
      @view = view
    end

    def call
      kept = SharePicture.for(@picture)
      return served(kept.png, current: true) if kept&.version == @picture.version

      drawn = draw_alone
      drawn ? served(drawn, current: true) : served(kept&.png, current: false)
    end

    private

    def served(png, current:) = (Served.new(png: png, current: current) if png.present?)

    def draw_alone
      SharePicture.transaction do
        next unless SharePicture.connection.select_value("SELECT pg_try_advisory_xact_lock(#{LOCK})")
        next if SharePicture.drawn_since(1.minute.ago).count >= DRAWS_PER_MINUTE

        card = @picture.card(@view)
        keep(card ? DrawService.call(card) : "")
      end
    rescue StandardError, LoadError => e # a LoadError when libvips is missing
      Rails.error.report(e, handled: true, context: { share_picture: [@picture.kind, @picture.subject] })
      keep("")
    end

    # An empty picture marks figures with nothing to draw, or that failed: they aren't tried again until they move.
    def keep(png)
      now = Time.current
      SharePicture.upsert({ kind: @picture.kind, subject: @picture.subject, locale: I18n.locale.to_s,
                            version: @picture.version, png: png, created_at: now, updated_at: now },
                          unique_by: %i[kind subject locale])
      SharePicture.keep_the_newest(@picture.kind)
      png.presence
    end
  end
end

# frozen_string_literal: true

module SharePictures
  # The kept picture, or one drawn now if nothing else is being drawn: docs/adr/0070-share-pictures.md.
  # Nil when neither: the page's general card goes out instead.
  class FetchService
    include Callable

    # +current+ is false for a picture of older figures, kept while a new one can't be drawn.
    Served = Data.define(:png, :current)

    # Tests are shared by hand: a crawler walking through the stock pages can't use up their share.
    DRAWS_PER_MINUTE = { tests: 10, pages: 20 }.freeze
    LOCK = Zlib.crc32("share_pictures") # one drawing at a time, across Puma's threads and every process
    WAIT = "2s"
    # Puma has 3 threads: one may wait for the drawing under way, so that one is always free for pages.
    WAITING = Concurrent::Semaphore.new(1)
    HUNG = "30s" # a drawing takes well under a second
    RETRY_FAILED_AFTER = 1.hour

    def initialize(picture:, view:)
      @picture = picture
      @view = view
    end

    def call
      kept = SharePicture.for(@picture)
      return served(kept.png, current: true) if kept&.version == @picture.version

      drawn = draw_alone unless kept&.failed_since?(RETRY_FAILED_AFTER.ago)
      drawn ? served(drawn, current: true) : served(kept&.png, current: false)
    end

    private

    def served(png, current:) = (Served.new(png: png, current: current) if png.present?)

    def draw_alone
      SharePicture.transaction do
        query("SET LOCAL idle_in_transaction_session_timeout = '#{HUNG}'")
        draw_unless_drawn if query("SELECT pg_try_advisory_xact_lock(#{LOCK})") || waited
      end
    rescue ActiveRecord::LockWaitTimeout
      nil
    rescue StandardError, LoadError => e # a LoadError when libvips is missing
      Rails.error.report(e, handled: true, context: { share_picture: [@picture.kind, @picture.subject] })
      failed
    end

    # The request we waited for may have drawn it, or failed.
    def draw_unless_drawn
      meanwhile = SharePicture.for(@picture)
      return meanwhile.png if meanwhile&.version == @picture.version
      return if meanwhile&.failed_since?(RETRY_FAILED_AFTER.ago) || !share_left?

      card = @picture.card(@view)
      keep(card && DrawService.call(card))
    end

    def waited
      return false unless WAITING.try_acquire

      begin
        query("SET LOCAL lock_timeout = '#{WAIT}'")
        query("SELECT pg_advisory_xact_lock(#{LOCK})")
        true
      ensure
        WAITING.release
      end
    end

    def query(sql) = SharePicture.connection.select_value(sql)

    def share_left?
      share = @picture.kind == "backtest" ? :tests : :pages
      drawn = SharePicture.drawn_since(1.minute.ago)
      drawn = share == :tests ? drawn.where(kind: "backtest") : drawn.where.not(kind: "backtest")
      drawn.count < DRAWS_PER_MINUTE.fetch(share)
    end

    # No picture marks figures with nothing to draw: they aren't tried again until they move.
    def keep(png)
      upsert({ version: @picture.version, png: png, failed_at: nil })
      png
    end

    # Keeps the picture of older figures, and tries again an hour later.
    def failed
      upsert({ failed_at: Time.current }, only: %i[failed_at])
      nil
    end

    def upsert(values, only: nil)
      now = Time.current
      row = { kind: @picture.kind, subject: @picture.subject, locale: I18n.locale.to_s,
              created_at: now, updated_at: now }
      SharePicture.upsert(row.merge(values), unique_by: %i[kind subject locale], update_only: only)
      SharePicture.keep_the_newest(@picture.kind)
    end
  end
end

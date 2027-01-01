# frozen_string_literal: true

module Assets
  # Which market's close of a date is set first, from the hours each exchange publishes
  # (docs/adr/0068-watched-instruments.md).
  module CloseOrder
    # +earliest+ and +latest+ span the random end of a closing auction and every change of hours since 1990.
    Session = Data.define(:zone, :earliest, :latest, :calendar) do
      # The first and the last second the close of +date+ can be set at, since the epoch.
      def bounds(date)
        noon = Time.utc(date.year, date.month, date.day, 12)
        midnight = noon.to_i - 43_200 - zone.tzinfo.period_for_utc(noon).utc_total_offset
        [earliest, latest].map { |hour| midnight + seconds(hour) }
      end

      private

      def seconds(hour) = hour.split(":").map(&:to_i).then { |hours, minutes| ((hours * 60) + minutes) * 60 }
    end

    def self.session(zone, earliest, latest = earliest, calendar: nil, key: nil)
      [key, Session.new(zone: ActiveSupport::TimeZone[zone], earliest:, latest:, calendar: calendar || key)]
    end

    SESSIONS = [
      session("America/New_York", "16:00", key: :new_york, calendar: :us),
      session("America/Toronto", "16:00", "16:10", key: :toronto),
      session("America/New_York", "15:00", "18:00", key: :sao_paulo), # both move their hours with New York's clocks
      session("America/New_York", "15:00", "17:00", key: :mexico),
      session("America/New_York", "11:48", "17:00", key: :futures), # from the first settlement to the end of the day
      session("Europe/London", "24:00", key: :currencies),
      session("Etc/UTC", "24:00", key: :crypto),
      session("Europe/Paris", "17:35", "17:36", key: :euronext),
      session("Europe/Berlin", "17:35", "20:00", key: :xetra), # 20:00 until November 2003
      session("Europe/Berlin", "17:30", "18:00", key: :stoxx),
      session("Europe/London", "16:35", "16:36", key: :london),
      session("Europe/Vienna", "17:30", "17:36", key: :vienna),
      session("Europe/Madrid", "17:35", "17:36", key: :madrid),
      session("Europe/Stockholm", "17:29", "17:30", key: :stockholm),
      session("Asia/Tokyo", "15:00", "15:30", key: :tokyo), # 15:30 since November 2024
      session("Asia/Hong_Kong", "16:00", "16:10", key: :hong_kong),
      session("Australia/Sydney", "16:00", "16:12", key: :sydney),
      session("Asia/Seoul", "15:00", "15:30", key: :seoul),
      session("Asia/Taipei", "13:30", "13:33", key: :taipei),
      session("Asia/Singapore", "17:00", "17:06", key: :singapore),
      session("Asia/Kolkata", "15:30", "15:40", key: :mumbai)
    ].to_h.freeze

    SUFFIXES = { nil => :new_york, ".PA" => :euronext, ".AS" => :euronext, ".BR" => :euronext, ".L" => :london,
                 ".DE" => :xetra }.freeze
    # The VIX's close is set at 16:15, after the shares', and still counts as theirs: ADR 0068 says why.
    INDEXES = {
      euronext: %w[^FCHI ^AEX ^BFX], xetra: %w[^GDAXI], stoxx: %w[^STOXX50E], london: %w[^FTSE], vienna: %w[^ATX],
      madrid: %w[^IBEX], stockholm: %w[^OMXSPI], tokyo: %w[^N225], hong_kong: %w[^HSI], sydney: %w[^AXJO],
      seoul: %w[^KS11], taipei: %w[^TWII], singapore: %w[^STI], mumbai: %w[^BSESN], sao_paulo: %w[^BVSP],
      mexico: %w[^MXX], toronto: %w[^GSPTSE],
      new_york: %w[^GSPC ^DJI ^IXIC ^NDX ^NYA ^RUT ^SP500TR ^TRAN ^W5000 ^XAL ^XAU ^XAX ^XNG ^XOI ^BKX ^VIX DAX]
    }.flat_map { |key, symbols| symbols.map { [it, key] } }.to_h.freeze
    # The source gives no hour for the close of the Treasury yields, so they are never known to close first.
    BY_CATEGORY = { "commodity" => :futures, "foreign_exchange" => :currencies, "crypto" => :crypto }.freeze
    # Every weekday of the years held, to find an order that holds whatever the clocks do.
    DAYS = (Date.new(1990, 1, 1)..Date.new(2027, 12, 31)).select(&:on_weekday?).freeze
    FIRST = Concurrent::Map.new
    TIMES = Concurrent::Map.new

    def self.session_of(asset)
      case asset.category
      when *BY_CATEGORY.keys then BY_CATEGORY[asset.category]
      when "index" then INDEXES[asset.symbol]
      when "stock", "etf" then SUFFIXES[asset.symbol[/\.[A-Z]+\z/]]
      end
    end

    def self.first?(watched, than:)
      earlier = session_of(watched)
      later = session_of(than)
      return false unless earlier && later
      return true if earlier == later

      FIRST.compute_if_absent([earlier, later]) do
        times(earlier).zip(times(later)).all? { |(_, latest), (earliest, _)| latest < earliest }
      end
    end

    def self.times(key)
      TIMES.compute_if_absent(key) { DAYS.map { SESSIONS[key].bounds(it) } }
    end
    private_class_method :times

    def self.same_calendar?(one, other)
      [one, other].map { SESSIONS[session_of(it)]&.calendar }.then { |a, b| a.present? && a == b }
    end
  end
end

# frozen_string_literal: true

module Arena
  # The names Claude's words in a letter may hold, those of its facts, and the names of every other asset and house
  # agent, which they may not, unless its stated reasons hold them too.
  class LetterNames
    CORPORATE_TAIL = /(?:,|\s+(?:Inc|Incorporated|Corp|Corporation|Company|Co|Holdings|Group|plc|PLC|N\.V|S\.A|SE|AG|
                     Ltd|Limited|Class|Trust|ETF|Common|Ordinary)\b).*\z/x
    ALWAYS = %w[Claude RSI ETF USD MACD].freeze
    MIN_LENGTH = 3

    attr_reader :reasons

    def initialize(facts)
      @facts = facts
      @reasons = facts["purchases"].flat_map { it["reasons"] }.join(" ")
    end

    # A neutral word in place of each name, so that the one after it does not look like the start of a sentence.
    # [outcome, the names of the purchase] for each purchase, longest name first.
    def purchases
      @facts["purchases"].map do |buy|
        names = [buy["symbol"], *buy["name"].values].compact_blank
        [buy["outcome"], (names + names.map { short(it) }).compact_blank.uniq.sort_by { -it.size }]
      end
    end

    def reasons_say?(phrase) = @reasons.downcase.squish.include?(phrase.downcase.squish)

    def own_say?(word) = own.any? { it.downcase.include?(word.downcase) }

    def mask(text) = text.gsub(pattern(own), "Qx")

    def others_in(text)
      text.to_enum(:scan, others_pattern).filter_map do
        hit = Regexp.last_match
        name = hit[0]
        next unless name.match?(/\A\p{Lu}/)

        name unless sentence_start?(text, hit.begin(0)) && name.match?(/\A\p{Lu}\p{Ll}+\z/)
      end.uniq
    end

    private

    def own
      @own ||= begin
        names = @facts["purchases"].flat_map { [it["symbol"], *it["name"].values] }
        (names + names.map { short(it) } + [@facts["agent"], "Alpha Arena", *ALWAYS]).compact_blank.uniq
      end
    end

    def others
      assets = Asset.pluck(:symbol, :name).flat_map do |symbol, name|
        [symbol.split(/[-.=^]/).first.then { it if it.match?(/\A\p{Lu}{3,}\z/) }, short(name)]
      end
      agents = Agent.where(user_id: nil).pluck(:name)
      models = %w[Opus Sonnet Haiku] - @facts["agent"].to_s.split
      ((assets + agents + models).compact.select { it.size >= MIN_LENGTH }.uniq - own)
        .reject { @reasons.downcase.include?(it.downcase) || own_downcased.include?(it.downcase) }
    end

    # Any case, so that "Nvidia" is NVIDIA, but only a capitalized match counts: "target" is no company.
    def own_downcased = @own_downcased ||= own.map(&:downcase)

    def others_pattern = @others_pattern ||= pattern(others, Regexp::IGNORECASE)

    def pattern(names, options = nil)
      return /(?!)/ if names.empty?

      alternatives = names.sort_by { -it.size }.map { Regexp.escape(it) }.join("|")
      Regexp.new("(?<![\\p{L}\\p{Nd}])(?:#{alternatives})(?![\\p{L}\\p{Nd}])", options)
    end

    def short(name) = name.to_s.sub(CORPORATE_TAIL, "").strip

    def sentence_start?(text, index) = text[0...index].match?(/(?:\A|[.!?:]\s+|\n)\s*\z/)
  end
end

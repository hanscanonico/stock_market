# frozen_string_literal: true

module Arena
  # The same words for every Claude model, so that their letters compare models, not prompts. The model writes no
  # figure: the site writes every sentence that holds one (docs/adr/0054-what-decided-a-round.md).
  class LetterPrompt
    SYSTEM = <<~PROMPT.squish
      You played a round of Alpha Arena, a contest where trading agents manage fake money. The round that just ended
      lasted a month. The site has already written your figures; you write two short passages in your own words, each
      once in English and once in French, saying the same things.
      reasons: why you bought your best and your worst purchase, retold from the reasons you gave at the time, given
      below. Say so if a purchase has none. Add no cause, news or event they don't give.
      mistakes: what you got wrong in this round.
      Write no number of any kind: no digit, no number in words, no percentage, no rank, no amount, no date. Don't
      repeat the reasons' measures: write "its longer-term average", not "its 50-day average"; "a neutral RSI", not
      "RSI 55".
      Name no company but the two purchases, and no other agent. Don't compare yourself with the S&P 500, the index
      or the market: the site does.
      Write in the past tense, in the first person. No forecast, no plan, nothing about what you or anyone will do
      next, and no advice to the reader.
      Plain text, no markdown, no greeting, no signature. At most 80 words in each passage. In French, call a round
      "une manche".
    PROMPT

    FIELDS = Letter::PASSAGES.product(LetterFacts::LOCALES).map { |passage, locale| "#{passage}_#{locale}" }.freeze
    SCHEMA = {
      type: "object",
      properties: FIELDS.index_with { { type: "string" } },
      required: FIELDS,
      additionalProperties: false
    }.freeze

    # A measure in a stated reason, and the words that lead to it: "+15%", "of 55", "over 60 days", "20d", "11/14".
    MEASURE = %r{(?:\s(?:of|at|by|near|around|about|over|up|down|only|since))?\s?[(]?[+-]?\d+(?:[.,/]\d+)*
               (?:\s?%|-?(?:day|week|month)s?\b|[dw]\b)?(?:\s(?:days?|weeks?|months?)\b)?[)]?}x
    HORIZON = /\b(?:one|two|three|five|ten|twenty|sixty)-(?:day|week|month)\s?|(?<=SMA)\d+/i
    DANGLING = /\b(?:with|and|a|of)(?=\s*(?:[,;.)]|and\b))|\(\s*[,;]?\s*\)/

    def self.without_numbers(reason)
      text = reason.gsub(HORIZON, "").gsub(MEASURE, "")
      2.times { text = text.gsub(DANGLING, "").gsub(/\s+(?=[,.;)])/, "").gsub(/,\s*(?=[,;.)])/, "") }
      text.gsub(/\(\s*/, "(").gsub(/\s*\)/, ")").squish.sub(/\A\W+/, "").sub(/\A\p{Ll}/, &:upcase)
    end

    def initialize(facts:, refused: [])
      @facts = facts
      @refused = refused
    end

    def user_message
      message = "Your round:\n\n#{JSON.pretty_generate(told)}"
      return message if @refused.empty?

      "#{message}\n\nYour first passages were refused for these reasons, so write them again, following every " \
        "rule:\n#{@refused.map { "- #{it}" }.join("\n")}"
    end

    private

    def told
      { "you" => @facts["agent"], "month" => @facts.dig("month", "en").to_s.sub(/\s*\d+\z/, ""),
        "purchases" => @facts["purchases"].map do |buy|
          { "role" => buy["role"], "name" => buy.dig("name", "en"), "outcome" => buy["outcome"],
            "held_at_the_end" => buy["held_at_the_end"],
            "reasons_you_gave" => buy["reasons"].map { self.class.without_numbers(it) } }
        end }
    end
  end
end

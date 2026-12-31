# frozen_string_literal: true

module Arena
  # Holds Claude's own words in a letter to what it may write (docs/adr/0054-what-decided-a-round.md): no number, no
  # future, no advice, no claim about the index, no name or cause its facts don't hold. Returns what it refused.
  class LetterCheck
    MAX_WORDS = 100
    MIN_WORDS = 5
    MAX_WORD_LENGTH = 30
    MARKUP = /[*#<>`\[\]{}|\\]/
    # Causes and news a model may add from what it knows: let through only when its stated reasons gave them.
    CAUSES = [
      [/\b(?:earnings|EPS)\b/i, /(?<!\p{L})(?:bénéfices?|BPA)(?!\p{L})/i],
      [/\b(?:quarterly|annual|financial)\sresults\b|\bresults\sseason\b/i,
       /(?<!\p{L})résultats\s(?:trimestriels|semestriels|annuels|financiers)|publication\sdes\srésultats/i],
      [/\b(?:revenue|sales|profits?|guidance)\b/i, /(?<!\p{L})(?:chiffre\sd'affaires|ventes|prévisions)(?!\p{L})/i],
      [/\b(?:news|headlines?|announce\w*|reported)\b/i,
       /(?<!\p{L})(?:les\snouvelles|des\snouvelles|actualités?|annonc\p{L}*|communiqué)(?!\p{L})/i],
      [/\bFed\b|\b(?:Federal\sReserve|central\sbanks?|ECB|interest\srates?|rate\s(?:cuts?|hikes?)|inflation|CPI|
        payrolls?|jobs\sreport)\b/x,
       /\bFed\b|(?<!\p{L})(?:Réserve\sfédérale|banques?\scentrales?|BCE|taux\sd'intérêt|(?:baisse|hausse)s?\sdes\staux|
        inflation)(?!\p{L})/xi],
      [/\b(?:tariffs?|trade\swar|elections?|government|regulators?|regulation|lawsuits?|FDA|sanctions?|war)\b/i,
       /(?<!\p{L})(?:droits\sde\sdouane|guerre\scommerciale|élections?|gouvernement|régulateurs?|réglementation|procès|
        sanctions?|guerre)(?!\p{L})/xi],
      [/\b(?:mergers?|acquisitions?|takeovers?|buybacks?|dividends?|CEO|analysts?|upgrades?|downgrades?|contracts?)\b/i,
       /(?<!\p{L})(?:fusions?|acquisitions?|rachats?|OPA|dividendes?|PDG|analystes?|contrats?)(?!\p{L})/i],
      [/\b(?:recalls?|scandals?|strikes?|outages?|hack(?:ed|s)?|breach(?:es)?|crisis|rumou?rs?|partnerships?|
        launch(?:ed|es)?|spending|demand|supply|storms?|weather)\b/xi,
       /(?<!\p{L})(?:scandales?|grèves?|pannes?|piratage|crises?|rumeurs?|partenariats?|lancements?|dépenses|
        la\sdemande|une\sdemande|approvisionnement|tempêtes?|météo)(?!\p{L})/xi],
      [/\b(?:the\s)?(?:broader\s)?markets?\s(?:had\s)?(?:rose|fell|rallied|dropped|sold\soff|slumped|surged|climbed|
        crashed|turned|rebounded|recovered|weakened|tumbled)\b|\bmarket\s(?:selloff|sell-off|rally|crash|downturn|
        rebound|slump|drop)\b|\b(?:beat|beating|beaten|outpaced?)\s(?:the\s)?market\b/xi,
       /(?<!\p{L})(?:(?:le\s)?marché\s(?:a\s|avait\s)?(?:monté|baissé|chuté|reculé|rebondi|progressé|grimpé|plongé|
        corrigé)|(?:baisse|hausse|chute|repli|rebond|correction|recul)\sdu\smarché|(?:battu|devancé)\sle\smarché)
        (?!\p{L})/xi]
    ].freeze

    def self.call(facts:, words:)
      names = LetterNames.new(facts)
      Letter::PASSAGES.product(LetterFacts::LOCALES).flat_map do |passage, locale|
        field = "#{passage}_#{locale}"
        new(words.fetch(field).to_s, locale, names, passage:).problems.map { "#{field}: #{it}" }
      end
    end

    def initialize(text, locale, names, passage: nil)
      @passage = passage
      @text = text.unicode_normalize(:nfc).tr("\u00a0\u202f\u2009’‘", "   ''")
      @locale = locale
      @language = LetterLanguage.for(locale)
      @names = names
    end

    def problems
      return ["is empty"] if @text.blank?

      [length, found("markup", MARKUP), found("a digit", /\S*\p{Nd}\S*/),
       found("a number in words", :number_words, retold: true), found("a rank", :ranks, retold: true),
       found("the future", :future), found("advice", :advice), index_names,
       found("a comparison with the index", :comparisons, retold: true), others, causes, outcomes, language].compact
    end

    private

    def plain = @plain ||= @names.mask(@text)

    def length
      words = @text.split
      if words.size > MAX_WORDS then "longer than #{MAX_WORDS} words"
      elsif words.size < MIN_WORDS then "shorter than #{MIN_WORDS} words"
      elsif words.any? { it.size > MAX_WORD_LENGTH } then "a word longer than #{MAX_WORD_LENGTH} letters"
      end
    end

    # +retold+: let through a hit that its stated reasons hold with the word after it ("two analysts"), or that
    # counts something other than a result.
    def found(what, pattern, retold: false)
      pattern = @language.public_send(pattern) if pattern.is_a?(Symbol)
      hits = plain.to_enum(:scan, pattern).filter_map do
        hit = Regexp.last_match
        hit[0].strip unless retold && retold?(hit[0].strip, plain[hit.end(0)..])
      end
      "#{what}: #{hits.uniq.join(', ')}" if hits.any?
    end

    def retold?(hit, after)
      return true if after.match?(@language.counted)

      @names.reasons_say?("#{hit}#{after[/\A\s*[\p{L}'-]+/]}")
    end

    def index_names
      hits = plain.to_enum(:scan, @language.index_names).map { Regexp.last_match[0] }
                  .reject { @names.reasons_say?(it) || @names.own_say?(it) }
      "the index: #{hits.uniq.join(', ')}" if hits.any?
    end

    # In what it got wrong, a purchase that lost may not have gained, nor the reverse: "Generac rose".
    def outcomes
      return unless @passage == "mistakes"

      hits = @names.purchases.flat_map do |outcome, names|
        verbs = @language.public_send(outcome == "lost money" ? :gains : :losses)
        names.flat_map do |name|
          @text.to_enum(:scan, /(?<![\p{L}\p{Nd}])#{Regexp.escape(name)}(?![\p{L}\p{Nd}])/).filter_map do
            hit = Regexp.last_match
            "#{name}#{@text[hit.end(0)..][verbs]}" if @text[hit.end(0)..].match?(verbs)
          end
        end
      end
      "a purchase said to have done the opposite: #{hits.uniq.join(', ')}" if hits.any?
    end

    def others
      hits = @names.others_in(plain)
      "a company or agent not in its facts: #{hits.join(', ')}" if hits.any?
    end

    def causes
      hits = CAUSES.flat_map do |patterns|
        next [] if patterns.any? { @names.reasons.match?(it) }

        without_profit_taking.to_enum(:scan, patterns[@locale == "fr" ? 1 : 0]).map { Regexp.last_match[0].strip }
      end
      "a cause its reasons don't give: #{hits.uniq.join(', ')}" if hits.any?
    end

    def without_profit_taking = plain.gsub(@language.taking_profits, " ")

    def language
      words = plain.downcase.scan(/\p{L}+/)
      own = words.count { @language.stopwords.include?(it) }
      other = LetterLanguage.for(@locale == "fr" ? "en" : "fr").stopwords
      "not written in #{@locale == 'fr' ? 'French' : 'English'}" unless own > words.count { other.include?(it) }
    end
  end
end

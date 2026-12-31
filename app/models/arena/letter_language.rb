# frozen_string_literal: true

module Arena
  # What Arena::LetterCheck refuses in a passage of Claude's words, in each language.
  LetterLanguage = Data.define(:number_words, :counted, :ranks, :future, :advice, :index_names, :comparisons,
                               :taking_profits, :gains, :losses, :stopwords) do
    def self.for(locale) = { "en" => LetterLanguage::EN, "fr" => LetterLanguage::FR }.fetch(locale.to_s)

    def self.words(list) = /(?<![\p{L}'-])(?:#{list.split.join('|')})(?![\p{L}-])/i
  end

  class LetterLanguage
    EN = new(
      number_words: words(<<~WORDS),
        zero two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen
        eighteen nineteen twenty thirty forty fifty sixty seventy eighty ninety hundreds? thousands? millions? billions?
        trillions? half halves halved thirds? quarters? fifths? tenths? dozens? twice doubled doubling tripled?
        tripling quadrupled? second fourth sixth seventh eighth ninth percent per\\scent percentages?
      WORDS
      # A number word before one of these counts no result: "two analysts", "three days left".
      counted: /\A\s(?:days?|weeks?|months?|sessions?|analysts?|agents?|signals?|flags?|indicators?|horizons?|
                reasons?|ways?|sides?|candidates?|picks?|slots?|times\sas)\b/ix,
      ranks: /\b(?:finished|came|ended(?:\sup)?|was|took)\s(?:first|last|top|bottom)\b|\b(?:first|last|top)\splace\b|
              \bwon\s(?:the\s)?(?:round|month|contest)\b|\bwinner\sof\sthe\s(?:round|month)\b|\bvictory\b|
              \bin\sthe\slead\b/ix,
      future: /'ll\b|\b(?:will|shall|won't)\b|\bgoing\sto\b|\bin\s(?:the\s)?future\b|\b(?:going|moving)\sforward\b|
               \bfrom\snow\son\b|\bnext\s(?:time|round|month|week|year|one)\b|\bI'd\b(?!\s(?:have|had|been))|
               \b(?:I|we)\s(?:want|plan|aim|intend|mean|hope|expect)\sto\b/ix,
      advice: /\b(?:you|your|yours|yourself|readers?|investors?)\b|\b(?:I|we)\s(?:recommend|suggest|advise|urge)\b|
               \bmy\sadvice\b|\b(?:I|we|one)\s(?:should|must|ought\sto)\b(?!\s(?:have|not\shave))|
               (?:\A|[.!?]\s+)(?:Don't|Do\snot|Never|Always|Consider|Buy|Sell|Avoid|Hold|Keep|Watch|Remember|Try|
               Stay|Cut|Trim|Take|Look|Be|Ignore|Follow|Bet|Copy|Get|Go)\b/ix,
      index_names: /\b(?:S\s?&\s?P|index|indices|indexes|benchmark|Nasdaq|Dow|SPY)\b/i,
      comparisons: /\b(?:outperform\w*|underperform\w*|outpac(?:e|ed|ing))\b|
                    \b(?:beat|beats|beating|beaten|trailed|trailing|trails|lagged|lagging|lags)\s(?:the\s)?
                    (?:index|indexes|market|S\s?&\s?P|benchmark|broader\smarket)\b/ix,
      taking_profits: /\b(?:take|took|taken|taking|lock(?:ed|ing)?\sin|book(?:ed|ing)?|unrealized|paper)\s
                       (?:some\s|my\s|any\s|no\s|a\s)?profits?\b|\bprofit-taking\b/ix,
      gains: /\A(?:'s\sshares)?\s(?:had\s|has\s)?(?:gained|rose|rallied|climbed|surged|soared|earned|paid\soff|
              made\s(?:me\s)?(?:money|the\smost))\b/ix,
      losses: /\A(?:'s\sshares)?\s(?:had\s|has\s)?(?:lost|fell|dropped|sank|slumped|plunged|tumbled|declined|
               cost\sme)\b/ix,
      stopwords: %w[the and of to was were my it its that for with because had as but this which not have by from an
                    at i me been when so than too did what while would could be is are]
    )

    # Futures by their endings, but not "montra", a past, nor the common words that merely end like one.
    FR_FUTURE_LOOKALIKES = %w[environs extra ultra contra intra mantra tantra sierra terra vera lira vrai vrais
                              embarras débarras escadrons chaperons liserons].freeze

    FR = new(
      number_words: words(<<~WORDS),
        zéro deux trois quatre cinq six sept huit neuf dix onze douze treize quatorze quinze seize vingts? trente
        quarante cinquante soixante cents? mille millions? milliards? moitié tiers quarts? deuxième troisième
        quatrième cinquième sixième septième huitième neuvième dixième centième dizaines? douzaines? centaines?
        milliers? doublé doubler doublement tripl\\p{L}* pour\\scent pourcentages?
      WORDS
      counted: /\A\s(?:jours?|semaines?|mois|séances?|analystes?|agents?|signaux|signal|indicateurs?|horizons?|
                raisons?|façons?|candidats?|choix)(?!\p{L})/ix,
      ranks: /(?<!\p{L})(?:(?:fini|finis|terminé|arrivé|classé|été)\s(?:premier|première|dernier|dernière)|
              (?:première|dernière)\splace|gagné\sla\smanche|remporté\sla\smanche|vainqueur\sde\sla\smanche|
              en\stête\sde\sla\smanche)(?!\p{L})/ix,
      future: /(?<!\p{L})(?:à\sl'avenir|désormais|dorénavant|la\sprochaine\sfois|prochaine\smanche|prochain\smois|
               je\svais|je\scompte|je\sveux|j'ai\sl'intention|je\sprévois|j'envisage|j'entends)(?!\p{L})|
               (?<!\p{L})(?!(?:#{FR_FUTURE_LOOKALIKES.join('|')})(?!\p{L}))
               (?:\p{L}*(?:er|ir|dr|ttr|vr|cr|pr|rr|aur|saur)|ir)(?:ai|as|a|ons|ez|ont)(?!\p{L})/ix,
      advice: /(?<!\p{L})(?:vous|votre|vos|lecteurs?|lectrices?|investisseurs?|il\sfaut|mon\sconseil|
               achetez|vendez|évitez|gardez|surveillez|pensez|considérez|essayez|méfiez)(?!\p{L})|
               (?<!\p{L})(?:je|nous)\s(?:recommande|conseille|suggère)|(?:\A|[.!?]\s+)(?:N'|Ne\s)?\p{L}+ez(?!\p{L})/ix,
      index_names: /(?<!\p{L})(?:S\s?&\s?P|indices?(?!\sde\sforce)|Nasdaq|Dow|SPY)(?!\p{L})/i,
      comparisons: /(?<!\p{L})(?:surperform\p{L}*|sous-perform\p{L}*|à\sla\straîne\sd\p{L}*|en\s(?:retard|avance)\ssur|
                    (?:battu|battre|bat|devancé|devancer|distancé)\s(?:l'indice|le\smarché|le\sS\s?&\s?P|
                    la\sréférence))(?!\p{L})/ix,
      taking_profits: /(?<!\p{L})(?:pris|prendre|prenais|prise|prises)\s(?:de\s|des\s|mes\s|aucun\s|pas\sde\s)?
                       bénéfices?|bénéfices?\slatents?(?!\p{L})/ix,
      gains: /\A\s(?:m'a\s|a\s|m'avait\s|avait\s)?(?:rapporté|gagné|monté|grimpé|progressé|bondi|fait\sgagner)
              (?!\p{L})/ix,
      losses: /\A\s(?:m'a\s|a\s|m'avait\s|avait\s)?(?:coûté|perdu|baissé|chuté|reculé|plongé|fait\sperdre)(?!\p{L})/ix,
      stopwords: %w[le la les des du de et un une mon ma mes que qui pour avec parce était est pas son sa ses ce
                    cette je il elle en sur plus mais j l d qu au aux dans ne trop avait ai été lui ont comme quand]
    )
  end
end

# frozen_string_literal: true

# The facts of December's monthly round of Claude Opus, as Arena::LetterFacts writes them, with the reasons it gave.
module LetterFactsExample
  def letter_facts
    { "agent" => "Claude Opus", "month" => { "en" => "December 2026", "fr" => "décembre 2026" },
      "figures" => { "return" => { "en" => "+6.31%", "fr" => "+6,31 %" },
                     "sp500_return" => { "en" => "-0.96%", "fr" => "-0,96 %" },
                     "return_without_best" => { "en" => "-3.21%", "fr" => "-3,21 %" } },
      "purchases" => [
        letter_purchase("best", "FTNT", "Fortinet Inc.", "+$9,514", "made money", [
          "Sharp +15% 20-day recovery with a neutral RSI of 55 and still 7.6% below its 50-day " \
          "average, leaving upside room.",
          "Current holding up 13% since entry, with a strong 20d return of +27% and RSI 67 that is " \
          "not yet overbought."
        ]),
        letter_purchase("worst", "GNRC", "Generac Holdings Inc.", "-$2,185", "lost money", [
          "Broad multi-horizon strength (+23% over 60 days, +14% over 20 days) with an RSI of 65 " \
          "that leaves room to run.",
          "Current holding with a solid 60d trend (+26%) and RSI 66; keeping it avoids turnover costs."
        ])
      ] }
  end

  def letter_purchase(role, symbol, name, result, outcome, reasons)
    { "role" => role, "symbol" => symbol, "name" => { "en" => name, "fr" => name },
      "result" => { "en" => result, "fr" => result }, "outcome" => outcome, "held_at_the_end" => role == "best",
      "reasons" => reasons }
  end

  def letter_words(**changes)
    { "reasons_en" => "I bought Fortinet because it had rebounded sharply and still sat below its longer-term " \
                      "average, which I read as room to recover. I bought Generac for its broad strength over " \
                      "several horizons, and kept it to avoid turnover costs.",
      "reasons_fr" => "J'ai acheté Fortinet parce qu'il avait fortement rebondi tout en restant sous sa moyenne de " \
                      "long terme, ce que j'ai pris pour une marge de reprise. J'ai acheté Generac pour sa vigueur " \
                      "sur plusieurs horizons, et je l'ai gardé pour éviter des frais de rotation.",
      "mistakes_en" => "I read every sharp rebound as the start of a trend. Generac showed that strength can fade, " \
                       "and my month rested on a single stock rather than on my method.",
      "mistakes_fr" => "J'ai pris chaque rebond pour le début d'une tendance. Generac a montré qu'une vigueur peut " \
                       "s'éteindre, et mon mois a reposé sur un seul titre plutôt que sur ma méthode." }
      .merge(changes.transform_keys(&:to_s))
  end
end

RSpec.configure { |config| config.include LetterFactsExample }

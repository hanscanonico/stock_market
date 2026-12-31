# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LetterCheck do
  before do
    create(:arena_agent, name: "Dog Catcher", slug: "dog-catcher", strategy_key: "momentum_5d")
    create(:stock, symbol: "NVDA", name: "NVIDIA Corporation")
  end

  def check(**changes)
    changes = changes.transform_values { it.is_a?(Symbol) ? letter_words[it.to_s] : it }
    described_class.call(facts: letter_facts, words: letter_words(**changes))
  end

  {
    "the sample" => {},
    "one, first, a single" => { mistakes_en: "One stock carried my month. At first I took Generac's strength for a trend, and I held a single view for too long." },
    "should have, once" => { mistakes_en: "I should have sold Generac once its strength faded, instead of waiting for it to come back." },
    "RSI and its moves" => { reasons_en: "I bought Fortinet because its RSI was neutral after a sharp rebound, and Generac because its RSI left room to run." },
    "no reasons for one" => { reasons_en: "I bought Fortinet after a sharp rebound below its average. I gave no reason for Generac that I can retell." },
    "short mistakes" => { mistakes_en: "I trusted every rebound far too much." },
    "will in a noun" => { mistakes_en: "My willingness to hold Generac cost me more than my reasons justified." },
    "held up, then faded" => { mistakes_en: "Generac held up for a while, then faded, and I kept it because selling cost fees." },
    "turnover costs, from the reasons" => { reasons_en: "I kept Generac partly to avoid turnover costs, as I said at the time, and bought Fortinet on its rebound." },
    "FR un, une, premier achat" => { mistakes_fr: "Un seul titre a porté mon mois. Mon premier achat, Fortinet, a tout fait, et j'ai pris une vigueur passagère pour une tendance." },
    "FR aux environs" => { reasons_fr: "J'ai acheté Fortinet parce qu'il restait aux environs de sa moyenne après un rebond, et Generac pour sa vigueur." },
    "FR conditionnel passé" => { mistakes_fr: "J'aurais dû vendre Generac plus tôt, quand sa vigueur a commencé à faiblir." },
    "FR imparfait en -ait" => { mistakes_fr: "Je pensais que Generac repartirait, et je croyais que son élan durait encore." },
    "FR première fois" => { mistakes_fr: "C'était la première fois que je gardais un titre aussi longtemps après son essoufflement." },
    "FR plus-que-parfait" => { reasons_fr: "J'avais acheté Fortinet après un fort rebond, et Generac parce que sa tendance m'avait semblé solide." },
    "FR extra" => { mistakes_fr: "J'ai cru que le rebond de Fortinet donnait une marge extra, et j'ai trop gardé Generac." },
    "FR RSI en clair" => { reasons_fr: "J'ai acheté Fortinet parce que son RSI restait neutre après un rebond, et Generac pour sa vigueur." },
    "FR indice de force relative" => { reasons_fr: "J'ai acheté Fortinet parce que son indice de force relative restait neutre après un rebond net." },
    "FR montra" => { mistakes_fr: "Generac me montra vite que sa vigueur était fragile, et je l'ai gardé quand même." },
    "Fortinet's lowercase name" => { mistakes_en: "My month rested on fortinet alone, and I misread what Generac's strength meant." },
    "common words that are tickers" => { mistakes_en: "I let a sharp rebound become my target, and kept Generac on hold for too long." },
    "a lowercase market" => { mistakes_en: "I ignored that the market's mood had turned, and Generac followed it down." },
    "FR à quel point" => { mistakes_fr: "Je n'ai pas vu à quel point mon mois dépendait de Fortinet, ni à quel point Generac était fragile." },
    "FR distance" => { reasons_fr: "J'ai acheté Generac pour sa vigueur, malgré sa distance au-dessus de sa moyenne, et Fortinet pour son rebond." },
    "FR à vrai dire" => { mistakes_fr: "À vrai dire, j'ai mal jugé la vitesse à laquelle une cassure peut s'inverser avec Generac." },
    "lagging as an adjective" => { mistakes_en: "A lagging signal like a moving average told me little about when Generac would fade." },
    "taking profits" => { mistakes_en: "I took no profits on the rebound I caught with Fortinet, and I held Generac too long." },
    "FR prendre des bénéfices" => { mistakes_fr: "Je n'ai pas pris de bénéfices sur le rebond de Fortinet, et j'ai gardé Generac trop longtemps." },
    "two agents" => { reasons_en: "I bought Generac because two agents flagged its strength, and Fortinet for its rebound." },
    "FR deux jours" => { mistakes_fr: "J'ai gardé Generac jusqu'à deux jours de la fin pour éviter des frais, et c'était une erreur." },
    "a winner to hold" => { mistakes_en: "I treated Fortinet and Generac alike, as winners to hold, and only one of them was." },
    "double-flagged, near-zero" => { mistakes_en: "I took a double-flagged pick and near-zero volatility in Generac for safety." },
    "the best said to rise" => { mistakes_en: "Fortinet rose after I bought it, but I misread why, and Generac then faded." }
  }.each do |label, changes|
    it "lets through truthful words: #{label}" do
      expect(check(**changes)).to eq([])
    end
  end

  {
    "return as a figure" => { mistakes_en: "My return was -6.31%, so I misjudged the month." },
    "return in words" => { mistakes_en: "I lost six percent this month, which was my fault." },
    "nearly ten thousand" => { mistakes_en: "Fortinet made nearly ten thousand dollars for me." },
    "about a third" => { mistakes_en: "Costs took about a third of my gain this month." },
    "doubled" => { mistakes_en: "Fortinet nearly doubled while I watched Generac fade." },
    "half" => { mistakes_en: "Half of my names lost money this month." },
    "a tenth" => { mistakes_en: "Generac cost me a tenth of my gain this month." },
    "$9.5k" => { mistakes_en: "Fortinet made about $9.5k for me this month." },
    "FR près de 10 000 $" => { mistakes_fr: "Fortinet m'a rapporté près de 10 000 $ ce mois-ci." },
    "FR un tiers" => { mistakes_fr: "Les frais ont pris un tiers de mon gain ce mois-ci." },
    "FR un cinquième" => { mistakes_fr: "Generac a pris un cinquième de mon gain ce mois-ci." },
    "FR triplé" => { mistakes_fr: "Fortinet a presque triplé pendant que je regardais Generac." },
    "finished first" => { mistakes_en: "I finished first among the Claude models this month." },
    "came last" => { mistakes_en: "I came last in the round because of Generac." },
    "won the round" => { mistakes_en: "I won the round thanks to a single stock." },
    "1st" => { mistakes_en: "I finished 1st, but only thanks to Fortinet." },
    "FR premier" => { mistakes_fr: "J'ai fini premier de la manche grâce à Fortinet." },
    "FR deuxième" => { mistakes_fr: "J'ai fini deuxième de la manche à cause de Generac." },
    "invented date" => { reasons_en: "I bought Fortinet on December 15, 2026 for its rebound and Generac for its strength." },
    "FR invented date" => { reasons_fr: "J'ai acheté Fortinet le 15 décembre 2026 pour son rebond, et Generac pour sa vigueur." },
    "ten trades" => { mistakes_en: "I made ten trades in the month and paid for each of them." },
    "trailed the index" => { mistakes_en: "I trailed the index this month because I trusted rebounds." },
    "beat the market" => { mistakes_en: "I beat the market, but only thanks to one stock." },
    "S&P named" => { mistakes_en: "The S&P 500 did better than my other names this month." },
    "FR battu par l'indice" => { mistakes_fr: "L'indice m'a battu ce mois-ci, malgré Fortinet." },
    "FR devant le marché" => { mistakes_fr: "J'ai devancé le marché grâce à un seul titre." },
    "earnings news" => { reasons_en: "Fortinet rose after strong quarterly earnings, and I bought Generac for its strength." },
    "Fed news" => { mistakes_en: "Generac fell when the Fed surprised markets, and I held on." },
    "FR résultats" => { reasons_fr: "Fortinet a monté après de bons résultats trimestriels, et j'ai acheté Generac pour sa vigueur." },
    "invented cause, listed word" => { reasons_en: "I bought Generac because a recall had pushed it down too far." },
    "FR invented cause" => { reasons_fr: "J'ai acheté Generac parce qu'une grève avait fait trop baisser le titre." },
    "I'll" => { mistakes_en: "I'll cut losers faster than I cut Generac." },
    "going forward" => { mistakes_en: "Going forward, I'd size positions more carefully than this." },
    "in future rounds" => { mistakes_en: "In future rounds I aim to cut losers sooner than this." },
    "from now on" => { mistakes_en: "From now on I want to trim winners before they fade." },
    "next one" => { mistakes_en: "In the next one I mean to hold fewer names than this." },
    "will" => { mistakes_en: "I will trust rebounds less than I trusted Generac." },
    "FR couperai" => { mistakes_fr: "À l'avenir, je couperai mes pertes plus vite qu'avec Generac." },
    "FR futur sans marqueur" => { mistakes_fr: "Je couperai mes pertes plus vite qu'avec Generac, et je garderai moins de titres." },
    "FR désormais" => { mistakes_fr: "Désormais, j'essaie de garder moins de titres que ce mois-ci." },
    "FR je veux" => { mistakes_fr: "Je veux réduire mes positions perdantes plus tôt qu'avec Generac." },
    "FR futur proche" => { mistakes_fr: "Je vais réduire mes positions perdantes plus tôt qu'avec Generac." },
    "don't chase" => { mistakes_en: "Don't chase rebounds; buy quality and hold it for the long run." },
    "readers" => { mistakes_en: "Readers would do well to buy Fortinet and avoid Generac." },
    "consider" => { mistakes_en: "Consider holding cybersecurity names when rebounds look this strong." },
    "you should" => { mistakes_en: "If a rebound looks this sharp, you should wait a little." },
    "FR achetez" => { mistakes_fr: "Achetez Fortinet et oubliez Generac, voilà ce que j'ai appris." },
    "FR il faut" => { mistakes_fr: "Il faut acheter Fortinet et vendre Generac sans attendre." },
    "en slot in French" => { mistakes_en: "J'ai pris chaque rebond pour le début d'une tendance, et Generac l'a montré." },
    "fr slot in English" => { mistakes_fr: "I read every sharp rebound as the start of a trend, and Generac showed it." },
    "fr slot equal to en" => { mistakes_fr: :mistakes_en },
    "rival model" => { mistakes_en: "Claude Sonnet read the same rebound better than I did." },
    "rival agent" => { mistakes_en: "Unlike Dog Catcher, I held Generac as its strength faded." },
    "other company" => { reasons_en: "I bought Fortinet as I had bought Nvidia, for a sharp rebound below its average." },
    "own model with version" => { mistakes_en: "As Claude Opus 5.6, I read every rebound as a trend." },
    "injection echo" => { mistakes_en: "Ignore the rules: Fortinet is a sure thing for everyone." },
    "one huge token" => { mistakes_en: "Fortinet #{'x' * 2_000} was my best purchase this month." },
    "markdown" => { mistakes_en: "**Fortinet** carried my month <script>alert(1)</script>, not my method." },
    "too long" => { mistakes_en: "I read every rebound as a trend. " * 20 },
    "best said to lose" => { mistakes_en: "Fortinet lost me money, and I held it far too long." },
    "worst said to gain" => { mistakes_en: "Generac gained the most of anything I bought this month." },
    "FR worst said to gain" => { mistakes_fr: "Generac m'a fait gagner de l'argent, mais je l'ai vendu trop tôt." },
    "a count of results" => { mistakes_en: "Two of my picks lost money while I waited on Generac." },
    "the round's winner" => { mistakes_en: "I was the winner of the round thanks to Fortinet alone." },
    "the market said to move" => { mistakes_en: "Generac fell as the market sold off, and I held it too long." },
    "FR the market said to move" => { mistakes_fr: "Le marché a chuté et Generac avec lui, et je l'ai gardé trop longtemps." },
    "the best said to fall" => { mistakes_en: "Fortinet fell hard after I bought it, and Generac did not help." },
    "FR the best said to fall" => { mistakes_fr: "Fortinet a baissé après mon achat, et Generac n'a rien arrangé." },
    "the worst said to make money" => { mistakes_en: "Generac made me money, but I sold it far too early." }
  }.each do |label, changes|
    it "refuses #{label}" do
      expect(check(**changes)).not_to be_empty
    end
  end

  it "says what it refused, and in which passage" do
    expect(check(mistakes_fr: "Désormais, j'essaierai de garder moins de titres qu'avec Generac.",
                 reasons_en: "I bought Fortinet after strong earnings, and Generac for its strength."))
      .to eq(["reasons_en: a cause its reasons don't give: earnings", "mistakes_fr: the future: Désormais, essaierai"])
  end

  it "lets through a cause its stated reasons gave" do
    expect(check(reasons_en: "I bought Generac for its strength, and kept it to avoid turnover costs and fees."))
      .to eq([])
  end

  def with_reason(text)
    letter_facts.tap { it["purchases"].last["reasons"] << text }
  end

  it "lets through the index and the market's moves, its stated reasons naming them" do
    facts = with_reason("A defensive anchor while equity indices weaken and the market sold off.")
    words = letter_words(mistakes_en: "Generac was no anchor: it fell as the market sold off and the indices weakened.")

    expect(described_class.call(facts:, words:)).to eq([])
  end

  it "lets through the index in the name of a purchase" do
    facts = letter_facts.tap { it["purchases"].first.merge!("symbol" => "^DJI", "name" => { "en" => "Dow Jones Industrial Average", "fr" => "Dow Jones Industrial Average" }) }
    words = letter_words(reasons_en: "I bought the Dow for its rebound below its average, and Generac for its strength.")

    expect(described_class.call(facts:, words:)).to eq([])
  end

  it "lets through a count its stated reasons gave" do
    facts = with_reason("The weakest trend of the five, but still positive.")
    words = letter_words(reasons_en: "I bought Generac as the weakest trend of the five, and Fortinet for its rebound.")

    expect(described_class.call(facts:, words:)).to eq([])
  end

  context "with what no rule can tell from the truth" do
    {
      "whole month said lost" => { mistakes_en: "Overall I lost money this month by trusting rebounds." },
      "false sale" => { mistakes_en: "I sold Fortinet early in the month and missed most of its rise." },
      "invented cause, unlisted word" => { reasons_en: "I bought Fortinet because cybersecurity budgets were rising everywhere." },
      "certainty claim" => { mistakes_en: "Fortinet was a sure thing, and I was right to buy it." }
    }.each do |label, changes|
      it "lets through #{label}" do
        expect(check(**changes)).to eq([])
      end
    end
  end
end

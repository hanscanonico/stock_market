# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Guides that say on which period the chart opens an indicator" do
  before { driven_by(:rack_test) }

  def opens_on(kind) = IndicatorConfig::REGISTRY.fetch(kind).default_period

  def read(guide, locale)
    visit article_path(slug: Article.find(guide).slug(locale), locale: (:fr if locale == :fr))
  end

  def expect_sentences(*sentences) = sentences.each { |sentence| expect(page).to have_text(sentence, normalize_ws: true) }

  it "lists the periods to tick beside the table of the best indicators", :aggregate_failures do
    [%i[sma ema], %i[stochastic], %i[atr], %i[williams_r roc mfi], %i[bollinger_bands cmf], %i[cci]]
      .zip([20, 5, 7, 9, 10, 14]) { |kinds, period| expect(kinds.map { |kind| opens_on(kind) }.uniq).to eq([period]) }

    read("best-technical-indicators", :en)
    expect(page).to have_css("th", text: "Usual setting")
    expect_sentences("Moving averages: tick 50, untick 20.", "Stochastic: tick 14, untick 5.", "ATR: tick 14, untick 7.",
                     "Williams %R, ROC and MFI: tick 14, untick 9.", "Bollinger Bands and CMF: tick 20, untick 10.", "CCI: tick 20, untick 14.")

    read("best-technical-indicators", :fr)
    expect(page).to have_css("th", text: "Réglage habituel")
    expect_sentences("Moyennes mobiles : cochez 50, décochez 20.", "Stochastique : cochez 14, décochez 5.", "ATR : cochez 14, décochez 7.",
                     "Williams %R, ROC et MFI : cochez 14, décochez 9.", "Bandes de Bollinger et CMF : cochez 20, décochez 10.",
                     "CCI : cochez 20, décochez 14.")
  end

  it "says which period to tick for the ATR", :aggregate_failures do
    atr = opens_on(:atr)

    read("average-true-range-atr", :en)
    expect_sentences("The pane opens on #{atr} sessions: tick 14 and untick #{atr} to see",
                     "The chart's ATR opens on #{atr} sessions, with Wilder's smoothing. Tick 14 and untick #{atr} for the usual setting.")

    read("average-true-range-atr", :fr)
    expect_sentences("Le panneau s'ouvre sur #{atr} séances : cochez 14 et décochez #{atr} pour retrouver",
                     "L'ATR du graphique s'ouvre sur #{atr} séances, avec le lissage de Wilder. Cochez 14 et décochez #{atr} pour le réglage habituel.")
  end

  it "says which period to tick for Bollinger Bands", :aggregate_failures do
    bands = opens_on(:bollinger_bands)

    read("bollinger-bands", :en)
    expect_sentences("Our chart opens the bands on #{bands} periods and also offers 20 and 50: tick 20 and untick #{bands} for Bollinger's setting.",
                     "then tick 20 and untick #{bands}.")

    read("bollinger-bands", :fr)
    expect_sentences("Notre graphique ouvre les bandes sur #{bands} périodes et propose aussi 20 et 50 : cochez 20 et décochez #{bands} pour le réglage de Bollinger.",
                     "puis cochez 20 et décochez #{bands}.")
  end

  it "says which period to tick for the stochastic", :aggregate_failures do
    stochastic = opens_on(:stochastic)

    read("stochastic-oscillator", :en)
    expect_sentences("It opens on a #{stochastic}-session lookback; tick 14 and untick #{stochastic} for the standard 14, 3, 3.",
                     "To see it on our chart, tick 14 and untick #{stochastic}.",
                     "On our chart, the stochastic opens on #{stochastic} and also offers 9, 14 and 21.")

    read("stochastic-oscillator", :fr)
    expect_sentences("Il s'ouvre sur une fenêtre de #{stochastic} séances ; cochez 14 et décochez #{stochastic} pour le standard 14, 3, 3.",
                     "Pour le voir sur notre graphique, cochez 14 et décochez #{stochastic}.",
                     "Sur notre graphique, le stochastique s'ouvre sur #{stochastic} et propose aussi 9, 14 et 21.")
  end

  it "says which periods to tick for the volume indicators", :aggregate_failures do
    mfi, cmf, force_index = %i[mfi cmf force_index].map { |kind| opens_on(kind) }

    read("volume-indicators-obv-mfi-cmf", :en)
    expect_sentences("The usual setting is 14 sessions, with lines at 80 and 20", "usually smoothed with a 13-period EMA",
                     "tick 14 and untick #{mfi} for the MFI, tick 20 and untick #{cmf} for the CMF, " \
                     "and tick 13 and untick #{force_index} for the Force Index.")

    read("volume-indicators-obv-mfi-cmf", :fr)
    expect_sentences("Le réglage habituel est de 14 séances, avec des lignes à 80 et 20", "généralement lissé sur une moyenne exponentielle à 13",
                     "cochez 14 et décochez #{mfi} pour le MFI, cochez 20 et décochez #{cmf} pour le CMF, " \
                     "puis cochez 13 et décochez #{force_index} pour le Force Index.")
  end

  it "says which periods to tick for a golden cross", :aggregate_failures do
    read("golden-cross-death-cross", :en)
    expect_sentences("add the SMA from the indicator picker, tick 50 and 200, and untick #{opens_on(:sma)}.")

    read("golden-cross-death-cross", :fr)
    expect_sentences("ajoutez la SMA depuis le sélecteur d'indicateurs, cochez 50 et 200, puis décochez #{opens_on(:sma)}.")
  end

  it "says how to see the RSI on another period", :aggregate_failures do
    rsi = opens_on(:rsi)

    read("rsi-indicator", :en)
    expect_sentences("It opens on #{rsi} sessions; to see it on 9, 21 or 25, tick that period and untick #{rsi}.")

    read("rsi-indicator", :fr)
    expect_sentences("sur #{rsi} séances. Pour le voir sur 9, 21 ou 25, cochez cette période et décochez #{rsi}.")
  end

  it "says on which period the chart opens the Aroon", :aggregate_failures do
    read("adx-indicator", :en)
    expect_sentences("(usually 25 sessions; our chart opens it on #{opens_on(:aroon)} and also offers 25)")

    read("adx-indicator", :fr)
    expect_sentences("(25 séances en général ; notre graphique l'ouvre sur #{opens_on(:aroon)} et propose aussi 25)")
  end

  it "tells the reader to tick only periods that the chart offers", :aggregate_failures do
    { sma: 50, ema: 50, stochastic: 14, atr: 14, williams_r: 14, roc: 14, mfi: 14, bollinger_bands: 20, cmf: 20, cci: 20, aroon: 25, force_index: 13 }
      .each { |kind, period| expect(IndicatorConfig::REGISTRY.fetch(kind).periods).to include(period), kind.to_s }
    expect(IndicatorConfig::REGISTRY.fetch(:sma).periods).to include(200)
    expect(IndicatorConfig::REGISTRY.fetch(:rsi).periods).to eq([9, 14, 21, 25])
    expect(IndicatorConfig::REGISTRY.fetch(:stochastic).periods).to eq([5, 9, 14, 21])
    expect(IndicatorConfig::REGISTRY.fetch(:bollinger_bands).periods).to eq([10, 20, 50])
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Guides that say on which period the chart opens an indicator" do
  before { driven_by(:rack_test) }

  def opens_on(kind) = IndicatorConfig::REGISTRY.fetch(kind).default_period
  def others_than(period, kind) = IndicatorConfig::REGISTRY.fetch(kind).periods - [period]

  def read(guide, locale)
    visit article_path(slug: Article.find(guide).slug(locale), locale: (:fr if locale == :fr))
  end

  def expect_sentences(*sentences) = sentences.each { |sentence| expect(page).to have_text(sentence, normalize_ws: true) }

  rows = { "SMA, EMA" => %i[sma ema], "ADX" => %i[adx], "RSI" => %i[rsi], "Stochasti" => %i[stochastic], "CCI" => %i[cci], "Williams" => %i[williams_r],
           "ROC" => %i[roc], "Bollinger" => %i[bollinger_bands], "ATR" => %i[atr], "MFI" => %i[mfi], "CMF" => %i[cmf] }

  { en: "Our charts open each of them on this setting.", fr: "Nos graphiques ouvrent chacun d'eux sur ce réglage." }.each do |locale, promise|
    it "keep the promise beside the table of the best indicators (#{locale})", :aggregate_failures do
      read("best-technical-indicators", locale)
      expect_sentences(promise)

      rows.each do |name, kinds|
        usual = find("th[scope='row']", text: name).ancestor("tr").all("td")[2].text
        expect(kinds.map { |kind| opens_on(kind).to_s }).to all(eq(usual[/\d+/])), "#{name}: #{usual}"
      end
    end
  end

  it "say which period the ATR opens on", :aggregate_failures do
    expect([opens_on(:atr), *others_than(14, :atr)]).to eq([14, 7, 21, 28])

    read("average-true-range-atr", :en)
    expect_sentences("with exactly this method, on 14 sessions, as in this article's figures.",
                     "The chart's ATR opens on 14 sessions, the usual setting, with Wilder's smoothing. It also offers 7, 21 and 28.")

    read("average-true-range-atr", :fr)
    expect_sentences("exactement selon cette méthode, sur 14 séances, comme dans les calculs de cet article.",
                     "L'ATR du graphique s'ouvre sur 14 séances, le réglage habituel, avec le lissage de Wilder. Il propose aussi 7, 21 et 28.")
  end

  it "say that Bollinger Bands open on their inventor's setting", :aggregate_failures do
    expect([opens_on(:bollinger_bands), *others_than(20, :bollinger_bands)]).to eq([20, 10, 50])

    read("bollinger-bands", :en)
    expect_sentences("Bollinger's defaults of 20 periods and 2 standard deviations work on most daily charts, and our chart opens on them. It also offers 10 and 50 periods.")

    read("bollinger-bands", :fr)
    expect_sentences("Les réglages de Bollinger, 20 périodes et 2 écarts-types, conviennent à la plupart des graphiques quotidiens. " \
                     "Notre graphique les utilise d'office, et propose aussi 10 et 50 périodes.")
  end

  it "say that the stochastic opens on the standard", :aggregate_failures do
    expect([opens_on(:stochastic), *others_than(14, :stochastic)]).to eq([14, 5, 9, 21])

    read("stochastic-oscillator", :en)
    expect_sentences("It opens on the standard 14, 3, 3.", "On our chart, the stochastic opens on 14 and also offers 5, 9 and 21.")

    read("stochastic-oscillator", :fr)
    expect_sentences("Il s'ouvre sur le standard 14, 3, 3.", "Sur notre graphique, le stochastique s'ouvre sur 14 et propose aussi 5, 9 et 21.")
  end

  it "say on which periods the volume indicators open", :aggregate_failures do
    expect(%i[mfi cmf force_index].map { |kind| opens_on(kind) }).to eq([14, 20, 13])

    read("volume-indicators-obv-mfi-cmf", :en)
    expect_sentences("The usual setting is 14 sessions, with lines at 80 and 20", "usually smoothed with a 13-period EMA",
                     "our chart opens the MFI on 14 sessions, the CMF on 20 and the Force Index on 13.")

    read("volume-indicators-obv-mfi-cmf", :fr)
    expect_sentences("Le réglage habituel est de 14 séances, avec des lignes à 80 et 20", "généralement lissé sur une moyenne exponentielle à 13",
                     "notre graphique ouvre le MFI sur 14 séances, le CMF sur 20 et le Force Index sur 13.")
  end

  it "say which average to add to see a golden cross", :aggregate_failures do
    expect(opens_on(:sma)).to eq(50)
    expect(others_than(50, :sma)).to include(200)

    read("golden-cross-death-cross", :en)
    expect_sentences("add the SMA from the indicator picker. It opens on 50 days: tick 200 as well.")

    read("golden-cross-death-cross", :fr)
    expect_sentences("ajoutez la SMA depuis le sélecteur d'indicateurs. Elle s'ouvre sur 50 jours : cochez aussi 200.")
  end

  it "say how to see the RSI on another period", :aggregate_failures do
    expect([opens_on(:rsi), *others_than(14, :rsi)]).to eq([14, 9, 21, 25])

    read("rsi-indicator", :en)
    expect_sentences("It opens on 14 sessions; to see it on 9, 21 or 25, tick that period and untick 14.")

    read("rsi-indicator", :fr)
    expect_sentences("sur 14 séances. Pour le voir sur 9, 21 ou 25, cochez cette période et décochez 14.")
  end

  it "say on which period the chart opens the Aroon", :aggregate_failures do
    expect(opens_on(:aroon)).to eq(25)

    read("adx-indicator", :en)
    expect_sentences("(usually 25 sessions, as on our chart)")

    read("adx-indicator", :fr)
    expect_sentences("(25 séances en général, comme sur notre graphique)")
  end
end

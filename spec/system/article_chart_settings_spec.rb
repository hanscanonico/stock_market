# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Guides that say on which period the chart opens an indicator" do
  before { driven_by(:rack_test) }

  def opens_on(kind) = IndicatorConfig::REGISTRY.fetch(kind).default_period

  def read(guide, locale)
    visit article_path(slug: Article.find(guide).slug(locale), locale: (:fr if locale == :fr))
  end

  it "lists the periods to tick beside the table of the best indicators", :aggregate_failures do
    opening = %i[sma ema stochastic atr williams_r roc mfi bollinger_bands cmf cci].index_with { |kind| opens_on(kind) }
    expect(opening).to eq(sma: 20, ema: 20, stochastic: 5, atr: 7, williams_r: 9, roc: 9, mfi: 9, bollinger_bands: 10, cmf: 10, cci: 14)

    read("best-technical-indicators", :en)
    expect(page).to have_css("th", text: "Usual setting")
    expect(page).to have_text("50 for the moving averages (instead of 20), 14 for the Stochastic (5), the ATR (7), Williams %R, " \
                              "the ROC and the MFI (9), and 20 for the Bollinger Bands and the CMF (10) and the CCI (14).")

    read("best-technical-indicators", :fr)
    expect(page).to have_text("50 pour les moyennes mobiles (au lieu de 20), 14 pour la stochastique (5), l'ATR (7), le Williams %R, " \
                              "le ROC et le MFI (9), et 20 pour les bandes de Bollinger et le CMF (10) et le CCI (14).")
  end

  it "says which period to tick for the ATR", :aggregate_failures do
    read("average-true-range-atr", :en)
    expect(page).to have_text("The pane opens on #{opens_on(:atr)} sessions: tick 14")
      .and have_text("The chart's ATR opens on #{opens_on(:atr)} sessions")

    read("average-true-range-atr", :fr)
    expect(page).to have_text("Le panneau s'ouvre sur #{opens_on(:atr)} séances : cochez 14", normalize_ws: true)
      .and have_text("L'ATR du graphique s'ouvre sur #{opens_on(:atr)} séances")
  end

  it "says which period to tick for Bollinger Bands", :aggregate_failures do
    read("bollinger-bands", :en)
    expect(page).to have_text("Our chart opens the bands on #{opens_on(:bollinger_bands)} periods and also offers 20 and 50")
      .and have_text("then tick 20 instead of #{opens_on(:bollinger_bands)}.")

    read("bollinger-bands", :fr)
    expect(page).to have_text("Notre graphique ouvre les bandes sur #{opens_on(:bollinger_bands)} périodes et propose aussi 20 et 50")
      .and have_text("puis cochez 20 au lieu de #{opens_on(:bollinger_bands)}.")
  end

  it "says which period to tick for the stochastic", :aggregate_failures do
    read("stochastic-oscillator", :en)
    expect(page).to have_text("The chart opens on a #{opens_on(:stochastic)}-session lookback; tick 14")
      .and have_text("tick 14 instead of #{opens_on(:stochastic)}.")
      .and have_text("Our chart opens on #{opens_on(:stochastic)} and also offers 9, 14 and 21.")

    read("stochastic-oscillator", :fr)
    expect(page).to have_text("Le graphique s'ouvre sur une fenêtre de #{opens_on(:stochastic)} séances ; cochez 14", normalize_ws: true)
      .and have_text("cochez 14 au lieu de #{opens_on(:stochastic)}.")
      .and have_text("Notre graphique s'ouvre sur #{opens_on(:stochastic)} et propose aussi 9, 14 et 21.")
  end

  it "tells the reader to tick only periods that the chart offers", :aggregate_failures do
    { sma: 50, ema: 50, stochastic: 14, atr: 14, williams_r: 14, roc: 14, mfi: 14, bollinger_bands: 20, cmf: 20, cci: 20 }
      .each { |kind, period| expect(IndicatorConfig::REGISTRY.fetch(kind).periods).to include(period), kind.to_s }
    expect(IndicatorConfig::REGISTRY.fetch(:stochastic).periods).to eq([5, 9, 14, 21])
    expect(IndicatorConfig::REGISTRY.fetch(:bollinger_bands).periods).to eq([10, 20, 50])
  end
end

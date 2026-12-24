# frozen_string_literal: true

require "rails_helper"

RSpec.describe FrenchSpacing do
  def kept(text) = I18n.with_locale(:fr) { described_class.keep(text) }.tr("\u00A0", "~")

  {
    "Quel impact ? Aucun ! Voici : un ; deux" => "Quel impact~? Aucun~! Voici~: un~; deux",
    "réglée sur « passe en dessous de »" => "réglée sur «~passe en dessous de~»",
    "environ 14,5 % de 200 € ou 1 000 $" => "environ 14,5~% de 200~€ ou 1~000~$",
    "Équipondéré, en % par an" => "Équipondéré, en~% par an",
    "le %K passe 20 %, avec un %D en %K" => "le %K passe 20~%, avec un %D en %K",
    "de 60 000 à 1 250 000 actions" => "de 60~000 à 1~250~000 actions",
    "en 2026 500 actions" => "en 2026 500 actions",
    "sur 20 1000 fois" => "sur 20 1000 fois",
    "Williams %R et la lettre $ seule" => "Williams %R et la lettre $ seule",
    "en %B, le %d %b %Y" => "en %B, le %d %b %Y"
  }.each do |text, expected|
    it "writes #{text.inspect} so that no line starts with a sign" do
      expect(kept(text)).to eq(expected)
    end
  end

  it "covers every French text of the locale files, and no English one", :aggregate_failures do
    I18n.t("nav", locale: :fr)
    french, english = I18n.backend.translations.values_at(:fr, :en).map { |texts| texts.to_s.scan(described_class::PLAIN_SPACES) }

    expect(french).to be_empty
    expect(english).not_to be_empty
    expect(I18n.t("alerts.actions.confirm_delete", locale: :fr)).to eq("Supprimer cette alerte\u00a0?")
  end

  it "keeps a percentage filled in later on one line", :aggregate_failures do
    expect(I18n.t("stock_moves.none_fell", locale: :fr, percent: 10)).to include("10\u00a0% ou plus")
    expect(I18n.t("stock_moves.none_fell", locale: :en, percent: 10)).not_to include("\u00a0")
  end

  it "leaves English alone" do
    expect(described_class.keep("60 000 : 14 %")).to eq("60 000 : 14 %")
  end
end

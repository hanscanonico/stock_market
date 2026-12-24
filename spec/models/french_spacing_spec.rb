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
    "Williams %R et la lettre $ seule" => "Williams %R et la lettre $ seule"
  }.each do |text, expected|
    it "writes #{text.inspect} so that no line starts with a sign" do
      expect(kept(text)).to eq(expected)
    end
  end

  it "leaves English alone" do
    expect(described_class.keep("60 000 : 14 %")).to eq("60 000 : 14 %")
  end
end

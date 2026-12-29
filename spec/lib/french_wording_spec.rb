# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The words of the French texts" do
  def texts(value, key = nil)
    case value
    when Hash then value.flat_map { |name, inner| texts(inner, [key, name].compact.join(".")) }
    when Array then value.flat_map { |inner| texts(inner, key) }
    else [[key, value.to_s]]
    end
  end

  let(:french) do
    I18n.t("nav", locale: :fr)
    texts(I18n.backend.translations.fetch(:fr)).to_h { |key, text| [key, text.gsub(/%\{\w+\}|\S+@\S+/, "")] }
  end

  { /\bemails?\b/i => "e-mail", /\bscreens?\b/i => "recherche enregistrée" }.each do |word, chosen|
    it "say #{chosen.inspect} everywhere" do
      expect(french.select { |_key, text| text.match?(word) }).to be_empty
    end
  end
end

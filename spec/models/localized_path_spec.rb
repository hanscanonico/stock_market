# frozen_string_literal: true

require "rails_helper"

RSpec.describe LocalizedPath do
  describe ".for" do
    it "prefixes French paths" do
      expect(described_class.for("/instruments/CL%3DF", :fr)).to eq("/fr/instruments/CL%3DF")
    end

    it "maps the English root to /fr" do
      expect(described_class.for("/", :fr)).to eq("/fr")
    end

    it "strips the prefix for English" do
      expect(described_class.for("/fr/alpha-arena", :en)).to eq("/alpha-arena")
      expect(described_class.for("/fr", :en)).to eq("/")
    end

    it "leaves an already French path unchanged" do
      expect(described_class.for("/fr/instruments", :fr)).to eq("/fr/instruments")
    end

    it "does not mistake a path merely starting with fr for a prefix" do
      expect(described_class.for("/fresh", :en)).to eq("/fresh")
    end
  end

  describe ".chosen_locale" do
    it "is the language in the address of a page that has one for each" do
      expect(%w[/fr /fr/pricing / /pricing].map { described_class.chosen_locale(it) }).to eq(%i[fr fr en en])
    end

    it "is none for a page with one address" do
      expect(described_class.chosen_locale("/users/sign_up")).to be_nil
    end
  end

  describe ".alternates" do
    it "maps each locale and x-default to an absolute URL" do
      expect(described_class.alternates("/fr/instruments/AAPL", "https://vantage-ledger.com")).to eq(
        "en" => "https://vantage-ledger.com/instruments/AAPL",
        "fr" => "https://vantage-ledger.com/fr/instruments/AAPL",
        "x-default" => "https://vantage-ledger.com/instruments/AAPL"
      )
    end
  end
end

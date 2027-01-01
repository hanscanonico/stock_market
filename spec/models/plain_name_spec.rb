# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlainName do
  it "keeps one line, without control characters or changes of writing direction" do
    expect(described_class.clean(" Jo\u202Ee\n\tSmith\u200B ")).to eq("Jo e Smith")
  end

  it "keeps accents, apostrophes and emoji" do
    expect(described_class.clean("Zoé l'Éclair 🐒")).to eq("Zoé l'Éclair 🐒")
  end

  it "finds what looks like a link" do
    expect(%w[http://x https://x.io www.spam spam.com bit.ly/x].map { described_class.link?(it) }).to all(be(true))
  end

  it "lets initials and decimals through" do
    expect(["J.R.", "Mr. T", "v2.0", "St. Louis"].map { described_class.link?(it) }).to all(be(false))
  end
end

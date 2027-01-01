# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlainName do
  it "keeps one line, without control characters or changes of writing direction" do
    expect(described_class.clean(" Jo\u202Ee\n\tSmith\u200B ")).to eq("Jo e Smith")
  end

  it "keeps accents, apostrophes and emoji" do
    expect(described_class.clean("Zoé l'Éclair 🐒")).to eq("Zoé l'Éclair 🐒")
  end

  it "finds what looks like a link, whatever dot it uses" do
    expect(%W[http://x https://x.io www.spam WWW.spam spam.com SPAM.COM bit.ly/x example\u3002com example\uFF0Ecom]
      .map { described_class.link?(it) }).to all(be(true))
  end

  it "lets initials, decimals and names written with a dot through" do
    expect(["J.R.", "Mr. T", "v2.0", "St. Louis", "Mr.Smith", "St.Louis"].map { described_class.link?(it) }).to all(be(false))
  end

  it "drops invisible fillers, so that a name can't be blank to the eye" do
    expect(described_class.clean("\u3164 \u115F\u2800\uFFA0")).to eq("")
  end

  it "keeps at most two accents on a letter" do
    expect(described_class.clean("A#{"\u0301" * 17}b")).to eq("A\u0301\u0301b")
  end
end

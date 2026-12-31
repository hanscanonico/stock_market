# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndexNames do
  def held(name) = "<span class=\"nowrap\">#{name}</span>"

  it "holds the names together in headings, and leaves other texts alone" do
    expect(described_class.hold("<h1 class=\"a\">The S&amp;P 500\nand the CAC 40</h1><p>The S&amp;P 500</p><h3>MSCI World</h3>"))
      .to eq("<h1 class=\"a\">The #{held('S&amp;P 500')}\nand the #{held('CAC 40')}</h1><p>The S&amp;P 500</p><h3>#{held('MSCI World')}</h3>")
  end

  it "leaves attributes alone, even after a sign that ends a tag" do
    link = '<a data-action="mouseenter->t#show" title="CAC 40" href="/x">'

    expect(described_class.hold("<h2>#{link}Nasdaq 100</a></h2>")).to eq("<h2>#{link}#{held('Nasdaq 100')}</a></h2>")
  end

  it "keeps escaped what was escaped" do
    expect(described_class.hold("<h2>&lt;b&gt; Dow Jones</h2>")).to eq("<h2>&lt;b&gt; #{held('Dow Jones')}</h2>")
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArticleBody do
  subject(:body) { described_class.new(html) }

  let(:html) do
    <<~HTML
      <div class="article-takeaways"><p class="article-takeaways-title">Key takeaways</p><ul><li>One</li></ul></div>
      <p>Intro</p>
      <h2>What is the RSI?</h2>
      <h2 id="settings">RSI settings</h2>
      <h2>What is the RSI?</h2>
      <h3>Not listed</h3>
    HTML
  end

  it "anchors each h2 with an id built from its text" do
    expect(body.headings.map(&:id)).to eq(%w[what-is-the-rsi settings what-is-the-rsi-2])
  end

  it "keeps an id the author set" do
    expect(body.to_html).to include('<h2 id="settings">RSI settings</h2>')
  end

  it "lists only h2 headings for the table of contents" do
    expect(body.headings.map(&:text)).to eq(["What is the RSI?", "RSI settings", "What is the RSI?"])
  end

  it "lifts the takeaways box out of the body" do
    expect(body.takeaways_html).to include("Key takeaways")
    expect(body.to_html).not_to include("Key takeaways")
  end

  it "wants a table of contents from three headings" do
    expect(body).to be_table_of_contents
    expect(described_class.new("<h2>One</h2><h2>Two</h2>")).not_to be_table_of_contents
  end

  context "without a takeaways box" do
    let(:html) { "<p>Intro</p><h2>Qu’est-ce que le RSI ?</h2>" }

    it "reports none and transliterates accented headings into ids" do
      expect(body).not_to be_takeaways
      expect(body.takeaways_html).to eq("")
      expect(body.headings.first.id).to eq("qu-est-ce-que-le-rsi")
    end
  end
end

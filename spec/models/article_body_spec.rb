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

  context "with tables that can be wider than the page" do
    let(:html) do
      <<~HTML
        <div class="article-table-wrap"><table></table></div>
        <h2>RSI settings</h2>
        <div class="article-table-wrap"><table></table></div>
        <h3>By
          <em>market</em></h3>
        <div class="article-table-wrap"><table></table></div>
        <div class="article-table-wrap"><table></table></div>
        <div class="article-table-wrap" aria-label="Latest figures"><table></table></div>
        <h2>Signals today</h2>
        <div class="article-table-wrap"><table></table></div>
        <div class="article-table-wrap" role="region" tabindex="0" aria-label="Signals today"><table></table></div>
      HTML
    end

    it "lets a keyboard reach each of them, under a name of its own", :aggregate_failures do
      frames = Nokogiri::HTML5.fragment(body.to_html).css(".article-table-wrap")

      expect(frames.pluck("aria-label")).to eq(["Table", "RSI settings", "By market", "By market (2)", "Latest figures",
                                                "Signals today (2)", "Signals today"])
      expect(frames.map { it.to_h.values_at("role", "tabindex") }).to eq(([%w[group 0]] * 6) + [%w[region 0]])
    end
  end

  context "with row names of any length" do
    let(:html) do
      table = "<table><thead><tr><th>A heading that stays as it is</th></tr></thead>" \
              "<tbody><tr><th>Minimum investment</th></tr><tr><th>Oct 29, 2007</th></tr></tbody></table>"
      %(<div class="article-table-wrap">#{table}</div><figure class="article-data"><div class="article-table-wrap">#{table}</div></figure>)
    end

    it "lets the long ones wrap, except in the tables made of live data" do
      wrapping = Nokogiri::HTML5.fragment(body.to_html).css(".article-name-wraps")

      expect(wrapping.map(&:text)).to eq(["Minimum investment"])
    end
  end

  context "with tables of words and of figures" do
    subject(:words) { Nokogiri::HTML5.fragment(described_class.new(html).to_html).css(".article-cell-words").map(&:text) }

    let(:html) { table("Indicator", rows) }
    let(:rows) do
      [["MACD", "Trend", "about 14.5 points", "at most 2 days", "Fails in a range"],
       ["RSI", "Speed", "about 3.25 points", "over the 3 months", "Stays above 70 in a trend"]]
    end

    def table(corner, rows)
      body = rows.map { |name, *cells| "<tr><th>#{name}</th>#{cells.map { "<td>#{it}</td>" }.join}</tr>" }.join
      %(<div class="article-table-wrap"><table><thead><tr><th>#{corner}</th></tr></thead><tbody>#{body}</tbody></table></div>)
    end

    it "marks the columns of words, and none of the figures that come with a unit" do
      expect(words).to eq(["Trend", "Fails in a range", "Speed", "Stays above 70 in a trend"])
    end

    context "with things compared side by side" do
      let(:html) { table("", [["Range", "80 / 20", "0 to 100"], ["Uses highs", "Yes", "No"]]) }

      it "marks every cell, so that neighbours look alike" do
        expect(words).to eq(["80 / 20", "0 to 100", "Yes", "No"])
      end
    end

    context "with nothing but figures side by side" do
      let(:html) { table("", [["Price", "$347.73", "$372.22"], ["Share", "60%", "65%"]]) }

      it("marks none") { expect(words).to be_empty }
    end

    context "with a table made of live data" do
      let(:html) { %(<figure class="article-data">#{table('Indicator', rows)}</figure>) }

      it("marks none") { expect(words).to be_empty }
    end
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

  context "with an FAQ section" do
    let(:html) do
      <<~HTML
        <h2>Settings</h2>
        <h3>Not a question</h3>
        <h2 id="faq">FAQ</h2>
        <h3>Is RSI 70 a sell signal?</h3>
        <p>Not by <em>itself</em>.</p>
        <p>Wait for a <a href="/articles/macd-indicator">MACD</a> cross.</p>
        <h3>What is a good RSI to buy?</h3>
        <p>Below 30.</p>
        <h2>After</h2>
        <h3>Outside the FAQ</h3>
      HTML
    end

    it "lists each h3 under the FAQ heading with its answer as plain text" do
      expect(body).to be_faq
      expect(body.faq.map(&:to_h)).to eq([
        { question: "Is RSI 70 a sell signal?", answer: "Not by itself. Wait for a MACD cross." },
        { question: "What is a good RSI to buy?", answer: "Below 30." }
      ])
    end
  end

  context "without an FAQ heading" do
    it "reports no questions" do
      expect(body).not_to be_faq
      expect(body.faq).to be_empty
    end
  end

  context "with a French article" do
    around { |example| I18n.with_locale(:fr) { example.run } }

    let(:html) do
      <<~HTML
        <div class="article-takeaways"><p>Rendement : 14,5 %</p></div>
        <h2>Et le <em>RSI</em> ?</h2>
        <p title="a : b">Croix « dorée » &amp; 60 000 $ <a href="/x">ici</a> ; fin</p>
        <script type="application/json">{"a" : 1}</script>
        <h2 id="faq">FAQ</h2><h3>Un signal ?</h3><p>Non : jamais.</p>
      HTML
    end

    it "keeps each sign beside its word, in the text only", :aggregate_failures do
      expect(body.takeaways_html).to include("Rendement&nbsp;: 14,5&nbsp;%")
      expect(body.to_html).to include("<em>RSI</em>&nbsp;?", '<a href="/x">ici</a>&nbsp;; fin',
                                      '<p title="a : b">Croix «&nbsp;dorée&nbsp;» &amp; 60&nbsp;000&nbsp;$ ', '{"a" : 1}')
    end

    it "does so in the table of contents, and changes no address or structured data", :aggregate_failures do
      expect(body.headings.first).to have_attributes(id: "et-le-rsi", text: "Et le RSI\u00A0?")
      expect(body.faq.sole).to have_attributes(question: "Un signal ?", answer: "Non : jamais.")
    end
  end
end

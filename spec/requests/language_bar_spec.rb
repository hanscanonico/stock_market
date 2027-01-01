# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Link to the visitor's language above a page" do
  def bar(path, browser:, from: nil)
    get path, headers: { "Accept-Language" => browser, "Referer" => from }.compact
    link = response.parsed_body.at_css(".language-bar a")
    [link.text, link["href"]] if link
  end

  it "leads to the same page in the language of the browser", :aggregate_failures do
    expect(bar("/", browser: "fr-FR,fr;q=0.9,en;q=0.8")).to eq(["Lire cette page en français", "/fr"])
    expect(bar("/fr/pricing?billing=yearly", browser: "en-US")).to eq(["Read this page in English", "/pricing?billing=yearly"])
    expect(bar("/articles/rsi-indicator", browser: "fr", from: "https://elsewhere.example/")).to eq(["Lire cette page en français", "/fr/articles/indicateur-rsi"])
  end

  it "stays on the site from an address with a slash too many" do
    expect(bar("/fr//pricing", browser: "en-US")).to eq(["Read this page in English", "/pricing"])
  end

  it "is not there for a reader of the page's language, of a third one, or of none", :aggregate_failures do
    ["en-US,en;q=0.9,fr;q=0.8", "de-DE", nil].each { |browser| expect(bar("/pricing", browser:)).to be_nil }
    expect(bar("/fr/pricing", browser: "fr-FR")).to be_nil
  end

  it "is not there on a page with one address, which is in the browser's language already" do
    expect(bar("/about", browser: "fr-FR")).to be_nil
  end

  it "is gone from the second page on" do
    expect(bar("/pricing", browser: "fr-FR", from: "http://www.example.com/")).to be_nil
  end

  it "is not there for a member, whose account has a language" do
    sign_in create(:user)

    expect(bar("/pricing", browser: "fr-FR")).to be_nil
  end
end

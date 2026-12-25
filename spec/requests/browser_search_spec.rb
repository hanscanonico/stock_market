# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The site's search in a browser's address bar" do
  def link(page)
    get page
    response.parsed_body.at_css("head link[rel=search][type='application/opensearchdescription+xml']")
  end

  def description(page)
    get link(page)["href"]
    Nokogiri::XML(response.body, &:strict)
  end

  def template(page) = description(page).at_css("Url[type='text/html']")["template"]
  def search(page, words) = get(template(page).delete_prefix(SeoHelper::SITE_URL).sub("{searchTerms}", CGI.escape(words)))

  it "opens the instrument asked for, in the language of the page", :aggregate_failures do
    create(:stock, symbol: "BAC", name: "Bank of America Corporation")

    search("/", "bank of america")
    expect(response).to redirect_to("/instruments/BAC")

    search("/fr/movers", "bac")
    expect(response).to redirect_to("/fr/instruments/BAC")
  end

  # Firefox refuses a description without this namespace.
  it "is written in the format browsers read, for the site's own address", :aggregate_failures do
    %w[/ /fr].each do |page|
      expect(description(page).root.namespace.href).to eq("http://a9.com/-/spec/opensearch/1.1/")
      expect(template(page)).to start_with("#{SeoHelper::SITE_URL}/")
    end
  end

  it "has the name of its link, short enough for browsers", :aggregate_failures do
    %w[/ /fr].each do |page|
      name = description(page).at_css("ShortName").text

      expect(name).to eq(link(page)["title"])
      expect(name.length).to be <= 16
    end
  end

  it "says what it finds in the language of the page", :aggregate_failures do
    expect(description("/").at_css("Description").text).to start_with("Find a stock")
    expect(description("/fr").at_css("Description").text).to start_with("Trouver une action")
  end

  it "shows an icon the site has, in the size it gives", :aggregate_failures do
    image = description("/").at_css("Image")
    icon = Rails.public_path.join(image.text.delete_prefix("#{SeoHelper::SITE_URL}/")).binread

    expect(icon[6, 2].unpack("C2")).to eq([image["width"], image["height"]].map(&:to_i))
    expect(icon.bytesize).to be < 10.kilobytes
  end
end

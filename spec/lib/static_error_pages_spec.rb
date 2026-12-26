# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The error pages of public/" do
  let(:pages) { Rails.public_path.glob("[45]*.html").to_h { |path| [path.basename.to_s, Nokogiri::HTML(path.read)] } }

  it "share one look, in the colours of the site", :aggregate_failures do
    looks = pages.values.map { |page| page.at_css("style").text }.uniq
    brand = Rails.root.join("app/assets/stylesheets/00-tokens-brand.css").read

    expect(pages.size).to eq(6)
    expect(looks.size).to eq(1)
    expect(looks.first.scan(/#\h{6}/).uniq.reject { |color| brand.include?(color) }).to be_empty
  end

  it "speak both languages and lead to the site", :aggregate_failures do
    pages.each do |name, page|
      expect(page.at_css("html")["lang"]).to eq("en"), name
      expect(page.at_css("section[lang=fr] h2")).to be_present, name
      expect(page.at_css("header a")["href"]).to eq("/"), name
      expect(page.at_css("meta[name=robots]")["content"]).to include("noindex"), name
    end
  end

  it "say the same as the site's own", :aggregate_failures do
    { "404.html" => "not_found", "429.html" => "too_many_requests", "500.html" => "failed" }.each do |name, page|
      titles = I18n.available_locales.map { |locale| I18n.t("error_pages.#{page}.title", locale: locale) }

      expect(pages.fetch(name).css("h1, h2").map(&:text)).to eq(titles), name
    end
    expect(pages.fetch("500.html").css("a[href^=mailto]").map(&:text).uniq).to eq([ContactHelper::SUPPORT_EMAIL])
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Icons" do
  def public_file(url) = Rails.public_path.join(URI(url).path.delete_prefix("/"))

  it "serves every icon that a page names, and the ones asked for by name alone", :aggregate_failures do
    get root_path
    links = response.parsed_body.css("link[rel~='icon'], link[rel='apple-touch-icon']").pluck("href")
    logo = response.parsed_body.css("script[type='application/ld+json']").filter_map { |script| JSON.parse(script.text)["logo"] }

    expect(links.size).to eq(3)
    expect(logo.size).to eq(1)
    [*links, *logo, "/favicon.ico", "/apple-touch-icon.png"].each { |url| expect(public_file(url)).to exist, url }
  end
end

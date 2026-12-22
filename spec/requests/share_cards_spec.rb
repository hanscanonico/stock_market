# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pictures of shared links" do
  def meta(name) = response.parsed_body.at("meta[property='#{name}'], meta[name='#{name}']")["content"]

  {
    "/" => "site-en", "/fr" => "site-fr", "/alpha-arena" => "arena-en", "/fr/alpha-arena" => "arena-fr"
  }.each do |path, card|
    it "gives #{path} the picture #{card}, at the size it announces" do
      get path

      expect([meta("og:image"), meta("twitter:image")]).to all(eq("https://vantage-ledger.com/share/#{card}.png"))
      size = Rails.public_path.join("share/#{card}.png").binread(8, 16).unpack("N2")
      expect([meta("og:image:width"), meta("og:image:height")].map(&:to_i)).to eq(size)
      expect(meta("og:image:alt")).to be_present
    end
  end
end

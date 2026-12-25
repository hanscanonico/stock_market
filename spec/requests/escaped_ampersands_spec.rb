# frozen_string_literal: true

require "rails_helper"

RSpec.describe "An address copied from the HTML without decoding it" do
  def location_of(address)
    get address
    response.location&.delete_prefix("http://www.example.com") if response.status == 301
  end

  it "goes to the page it meant, however many times it was escaped", :aggregate_failures do
    expect(location_of("/instruments?category=stock&amp;page=2")).to eq("/instruments?category=stock&page=2")
    expect(location_of("/fr/instruments?category=stock&amp%3Bamp%3Bamp%3Bpage=2")).to eq("/fr/instruments?category=stock&page=2")
    expect(location_of("/instruments?amp;category=stock&page=1&AMP;page=2")).to eq("/instruments?category=stock&page=1&page=2")
  end

  it "leaves an ampersand that belongs to a value", :aggregate_failures do
    ["/instruments?search=AT%26amp%3BT", "/instruments?search=amp%3B", "/instruments?search=amp"].each do |address|
      expect(location_of(address)).to be_nil
      expect(response).to have_http_status(:ok)
    end
  end
end

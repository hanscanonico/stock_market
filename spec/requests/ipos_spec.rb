# frozen_string_literal: true

require "rails_helper"

RSpec.describe "GET /after-an-ipo" do
  before { seed_ipo_market }

  ["stock[a]=1", "stock[]=SPCX", "stock[][a]=1"].each do |odd|
    it "opens on the featured stock for ?#{odd}, which names none", :aggregate_failures do
      get "/after-an-ipo"
      usual = page_text

      get "/after-an-ipo?#{odd}"

      expect(response).to have_http_status(:ok)
      expect(page_text).to eq(usual)
    end
  end

  def page_text = response.parsed_body.at_css("main").text.squish
end

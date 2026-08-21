# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Articles", type: :request do
  describe "GET /articles" do
    it "returns 200" do
      get articles_path
      expect(response).to have_http_status(:ok)
    end

    it "includes article titles" do
      get articles_path
      expect(response.body).to include("Stock Market")
    end
  end

  describe "GET /articles/:slug" do
    it "returns 200 for a valid slug" do
      get article_path("investir-en-bourse")
      expect(response).to have_http_status(:ok)
    end

    it "returns 200 for guide-crypto-bitcoin" do
      get article_path("guide-crypto-bitcoin")
      expect(response).to have_http_status(:ok)
    end

    it "returns 200 for communautes-finance-personnelle" do
      get article_path("communautes-finance-personnelle")
      expect(response).to have_http_status(:ok)
    end

    it "returns 404 for an unknown slug" do
      get article_path("unknown-article")
      expect(response).to have_http_status(:not_found)
    end

    it "renders the static 404 page for an unknown slug" do
      get article_path("unknown-article")
      expect(response.body).to include("404 Not found")
      expect(response.body).to include("The page you were looking for doesn’t exist")
    end

    it "includes the article content" do
      get article_path("investir-en-bourse")
      expect(response.body).to include("S&amp;P 500")
    end

    it "includes a canonical meta tag" do
      get article_path("investir-en-bourse")
      expect(response.body).to include('rel="canonical"')
    end
  end
end

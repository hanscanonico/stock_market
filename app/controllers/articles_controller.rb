# frozen_string_literal: true

class ArticlesController < ApplicationController
  # updated_on is the sitemap lastmod: change it when an article's text changes, in either language.
  ARTICLES = [
    {
      slug: "investir-en-bourse",
      title_key: "articles.investir-en-bourse.title",
      description_key: "articles.investir-en-bourse.description",
      updated_on: Date.new(2026, 3, 18)
    },
    {
      slug: "guide-crypto-bitcoin",
      title_key: "articles.guide-crypto-bitcoin.title",
      description_key: "articles.guide-crypto-bitcoin.description",
      updated_on: Date.new(2026, 3, 18)
    },
    {
      slug: "communautes-finance-personnelle",
      title_key: "articles.communautes-finance-personnelle.title",
      description_key: "articles.communautes-finance-personnelle.description",
      updated_on: Date.new(2026, 3, 18)
    },
    {
      slug: "strategie-dca-investissement-programme",
      title_key: "articles.strategie-dca-investissement-programme.title",
      description_key: "articles.strategie-dca-investissement-programme.description",
      updated_on: Date.new(2026, 3, 18)
    },
    {
      slug: "performance-sp500-historique",
      title_key: "articles.performance-sp500-historique.title",
      description_key: "articles.performance-sp500-historique.description",
      updated_on: Date.new(2026, 3, 18)
    },
    {
      slug: "investir-100-euros-mois-bitcoin",
      title_key: "articles.investir-100-euros-mois-bitcoin.title",
      description_key: "articles.investir-100-euros-mois-bitcoin.description",
      updated_on: Date.new(2026, 3, 18)
    }
  ].freeze

  def index
    @articles = ARTICLES
  end

  def show
    @article = ARTICLES.find { |a| a[:slug] == params[:slug] }
    raise ActiveRecord::RecordNotFound unless @article
  end
end

# frozen_string_literal: true

class ArticlesController < ApplicationController
  ARTICLES = [
    {
      slug: "investir-en-bourse",
      title_key: "articles.investir-en-bourse.title",
      description_key: "articles.investir-en-bourse.description"
    },
    {
      slug: "guide-crypto-bitcoin",
      title_key: "articles.guide-crypto-bitcoin.title",
      description_key: "articles.guide-crypto-bitcoin.description"
    },
    {
      slug: "communautes-finance-personnelle",
      title_key: "articles.communautes-finance-personnelle.title",
      description_key: "articles.communautes-finance-personnelle.description"
    },
    {
      slug: "strategie-dca-investissement-programme",
      title_key: "articles.strategie-dca-investissement-programme.title",
      description_key: "articles.strategie-dca-investissement-programme.description"
    },
    {
      slug: "performance-sp500-historique",
      title_key: "articles.performance-sp500-historique.title",
      description_key: "articles.performance-sp500-historique.description"
    },
    {
      slug: "investir-100-euros-mois-bitcoin",
      title_key: "articles.investir-100-euros-mois-bitcoin.title",
      description_key: "articles.investir-100-euros-mois-bitcoin.description"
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

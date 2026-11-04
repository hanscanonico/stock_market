# frozen_string_literal: true

class ArticlesController < ApplicationController
  def index
    @page = Articles::IndexPage.build
  end

  # Each locale has its own slug; any other slug of the article (including the pre-English ones) moves permanently.
  def show
    article = Article.for_slug(params[:slug])
    raise ActiveRecord::RecordNotFound unless article
    return redirect_to(article_path(article.slug), status: :moved_permanently) unless params[:slug] == article.slug

    @page = Articles::ShowPage.build(article: article)
  end
end

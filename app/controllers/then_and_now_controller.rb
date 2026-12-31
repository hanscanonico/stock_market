# frozen_string_literal: true

class ThenAndNowController < ApplicationController
  def index
    @page = ThenAndNow::IndexPage.build(**ThenAndNow::Question::PARAMS.index_with { params[it] })
  end

  def show
    @page = ThenAndNow::ShowPage.build(slug: params[:slug])
  end
end

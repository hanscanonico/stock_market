# frozen_string_literal: true

class ComparisonsController < ApplicationController
  include QuoteRequests

  def index
    chosen = params.values_at(:first, :second).compact_blank.map { |symbol| symbol.to_s.upcase }
    @page = Comparisons::IndexPage.build(first: chosen.first, second: chosen.second)
    return redirect_to comparison_path(@page.pair) if @page.pair && !@page.refusal

    flash.now[:alert] = t("compare.index.#{@page.refusal}", first: @page.first, second: @page.second) if @page.refusal
  end

  def show
    @page = Comparisons::ShowPage.build(symbols: Comparisons::Pair.parse(params[:pair]))
    return redirect_to comparison_path(@page.pair), status: :moved_permanently if @page.pair.slug != params[:pair]

    ask_as_the_page_opens { ask_for_list(@page.price_list) }
  end
end

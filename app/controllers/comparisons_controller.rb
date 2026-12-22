# frozen_string_literal: true

class ComparisonsController < ApplicationController
  def index
    chosen = params.values_at(:first, :second).compact_blank.map { |symbol| symbol.to_s.upcase }
    return redirect_to comparison_path(Comparisons::Pair.for(*chosen)) if chosen.uniq.size == 2

    @page = Comparisons::IndexPage.build(first: chosen.first, second: chosen.second)
    flash.now[:alert] = t("compare.index.same") if chosen.size == 2
  end

  def show
    @page = Comparisons::ShowPage.build(symbols: Comparisons::Pair.parse(params[:pair]))
    redirect_to comparison_path(@page.pair), status: :moved_permanently if @page.pair.slug != params[:pair]
  end
end

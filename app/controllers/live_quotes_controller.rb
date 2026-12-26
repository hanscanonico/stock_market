# frozen_string_literal: true

class LiveQuotesController < ApplicationController
  include QuoteRequests
  include OpenPageRequests
  include ScreenerTracking

  INDEX_STUDIES = [AverageCrosses::IndexPage, BearMarkets::IndexPage, CalendarMonths::IndexPage,
                   Corrections::IndexPage, DailyMoves::IndexPage, Elections::IndexPage,
                   Extremes::IndexPage, FedChairs::IndexPage, HalfYears::IndexPage, JanuaryBarometers::IndexPage,
                   JanuaryEffects::IndexPage, Milestones::IndexPage, MonthTurns::IndexPage,
                   PresidentialCycles::IndexPage, Presidents::IndexPage, Quarters::IndexPage,
                   RecordHighs::IndexPage, Streaks::IndexPage, SuperBowls::IndexPage, YearlyFalls::IndexPage]
                  .index_by { |page| page::STUDY }.freeze
  GROUPS = [Cac40Stocks::IndexPage, Sectors::IndexPage, LargestEtfs::IndexPage].index_by { |page| page::GROUP }.freeze

  helper_method :noted_close

  before_action { head :not_found unless LiveQuotes::Board.enabled? }
  before_action :members_only, only: %i[alerts alert_preview]

  def show
    asset = Asset.find_by!(symbol: params.expect(:symbol))
    LiveQuotes::WeekBoard.ask(asset.symbol) if params[:period] == "week" && !asset.retired?
    @live = LiveQuotes::InstrumentPrice.build(asset: asset, period: params[:period] == "week" ? :week : :day)
                                       .in(params.permit(:currency)[:currency])
    ask_for_instrument(@live)
    answer_until(@live.converted&.awaited? ? LiveQuotes::InstrumentPrice::WHEN_AWAITED : @live.next_update)
  end

  # First the frame that the header loads where it has room, then its refreshes.
  def header
    @index = LiveQuotes::HeaderIndex.build
    answer_with(@index)
    respond_to do |format|
      format.html { render partial: "header_frame", locals: { index: @index }, layout: false }
      format.turbo_stream
    end
  end

  def markets
    @markets = LiveQuotes::Markets.build(paused: helpers.prices_paused?)
    answer_with(@markets)
  end

  def list
    @list = asked_list(extended_hours: params[:extended_hours] != "false", drawn: params[:drawn] == "true",
                       yearly: params[:yearly] == "true", compared: params[:compared] == "true")
    @levels_shown = params[:levels] == "true"
    answer_with(@list)
  end

  # The list above a member's alerts, with what their indicators become at those prices.
  def alerts
    @list = asked_list(extended_hours: false)
    known = @list.known_prices.map(&:asset)
    @alerts = current_user.indicator_alerts.includes(:asset).where(id: params[:alerts].to_s.split(","), asset: known)
    @fired = @alerts.select { it.last_triggered_at&.after?(1.day.ago) }
    @values_now = IndicatorAlerts::ValuesNow.build(alerts: @alerts, list: @list)
    read_price_alerts(known)
    answer_with(@list)
  end

  # The indicators of an alert still being filled in, at the newest price.
  def alert_preview
    alert = IndicatorAlert.new(params.permit(:asset_id, *ScreenerCriteria.attribute_names.map(&:to_sym)))
    saved = current_user.indicator_alerts.find_by(id: params[:alert_id].to_s)
    @preview = IndicatorAlerts::Preview.build(alert, saved: saved)
    @list = @preview.list
    answer_with(@list)
  end

  def ready_screen
    @page = Screeners::ReadyScreenPage.build(screen: Screeners::ReadyScreen.find(params.expect(:slug)))
    @list = @page.list
    @values_now = @page.values_now
    answer_with(@page)
  end

  # The first matches of both, on the screener's front page.
  def ready_screens
    @previews = Screeners::ReadyPreviews.build
    answer_with(@previews)
  end

  # The matches of a member's scan, with what its indicator becomes at those prices, and those that joined them.
  def screen
    @list = LiveQuotes::PriceList.new(Asset.where(symbol: listed(:symbols, LiveQuotes::PriceList::MOST)))
    criteria = asked_criteria
    near = listed(:near, Indicators::ScreenerScanService::NEAR)
    @scan = Screeners::LiveScan.new(criteria: criteria, list: @list, near: near) if criteria
    @values_now = @scan&.values_now
    answer_with(@scan || @list)
  end

  def indexes
    @now = LiveQuotes::IndexesNow.new(params.expect(:symbols).split(",").first(LiveQuotes::IndexesNow::MOST))
    answer_with(@now)
  end

  # With what the current prices would change in the page's own figures.
  def index_study
    @page = INDEX_STUDIES.fetch(params.expect(:study)).build
    @now = LiveQuotes::IndexesNow.new(@page.indexes.map(&:symbol))
    answer_with(@now)
  end

  # The key figures of the indexes, side by side.
  def statistics
    @standings = Statistics::Standings.new
    @now = LiveQuotes::IndexesNow.new(@standings.symbols)
    answer_with(@now)
  end

  # Where the day in progress would stand among the largest moves of a stock.
  def record_days
    @page = RecordDays::ShowPage.build(symbol: params.expect(:symbol))
    @now = LiveQuotes::IndexesNow.new([@page.symbol])
    answer_with(@now)
  end

  # The table of a guide, in the guide's own number format.
  def snapshot
    @list = asked_list(extended_hours: false)
    answer_with(@list)
  end

  # The table of the RSI guide.
  def rsi
    @states = Articles::RsiStates.build(symbols: params.expect(:symbols).split(",").first(LiveQuotes::IndexesNow::MOST))
    answer_with(@states.list)
  end

  def current_markets
    @page = CurrentMarkets::IndexPage.build
    answer_with(@page.list)
  end

  # Without an answer the page keeps its figures and stops asking.
  def period_markets
    @page = Markets::PeriodPage.at(params.expect(:year), params[:part])
    @page.now ? answer_with(@page.now) : head(:no_content)
  end

  def group_returns
    @page = group_page(params.expect(:group))
    @page.now ? answer_with(@page.now) : head(:no_content)
  end

  def currency_returns
    @page = CurrencyReturns::Page.build(currency: params.expect(:currency), period: params[:period])
    @page.now ? answer_with(@page.now) : head(:no_content)
  end

  def currency_years
    @page = CurrencyYears::Page.build(currency: params.expect(:currency))
    @page.now ? answer_with(@page.now) : head(:no_content)
  end

  def performers
    @page = Performers::IndexPage.build
    @page.now ? answer_with(@page.now) : head(:no_content)
  end

  def yearly_runs
    @page = YearlyRuns::IndexPage.build
    @page.now ? answer_with(@page.now) : head(:no_content)
  end

  def simulation
    @simulation = Investments::LiveSimulation.build(params.expect(:holdings))
    @simulation ? answer_with(@simulation.live_prices) : head(:no_content)
  end

  def movers
    @today = Movers::IndexPage.build.today
    ask_for_movers(@today)
    answer_until(@today.next_update)
  end

  private

  # The day that the open page gives in the header of its prices, or in that of +group+.
  def noted_close(group = nil)
    group ? params.permit(noted: {}).dig(:noted, group.to_s) : params.permit(:noted)[:noted]
  end

  # Those that went off lately may still be waiting on the page.
  def read_price_alerts(assets)
    price_alerts = current_user.price_alerts.includes(:asset).where(asset: assets)
    @waiting = price_alerts.waiting
    @gone_off = price_alerts.gone_off.where(updated_at: 1.day.ago..)
  end

  def group_page(name)
    period = params[:period]
    return GROUPS[name].build(period: period) if GROUPS.key?(name)

    AssetGroups::ShowPage.build(asset_group: StockGroup[name] || EtfGroup.find(name), period: period)
  end

  def listed(name, most) = params[name].to_s.split(",").first(most)

  def asked_list(**)
    symbols = params.expect(:symbols).split(",").first(LiveQuotes::PriceList::MOST)
    LiveQuotes::PriceList.new(Asset.where(symbol: symbols).in_order_of(:symbol, symbols), **)
  end

  # Only for a member who has run this scan.
  def asked_criteria
    return unless user_signed_in?

    screener = Screeners::IndexPage.build(params: params.permit(*Screeners::IndexPage::CRITERIA),
                                          ability: current_ability, user: current_user)
    screener.criteria if screener.criteria.valid? && screener_scan_counted?(screener.scan_fingerprint)
  end

  def answer_with(list)
    ask_for_list(list)
    answer_until(list.next_update)
  end
end

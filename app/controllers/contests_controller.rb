# frozen_string_literal: true

# The public page that explains a contest between friends and starts one (docs/adr/0069-contests-between-friends.md).
class ContestsController < ApplicationController
  def new
    @page = Contests::NewPage.build(contest: Contest.new(months: Contest::LENGTHS["three_months"]))
  end

  # A bot that fills the hidden field gets the empty form again, and nothing is kept. A form sent too fast comes back
  # as it was typed.
  def create
    return redirect_to(new_contest_path, status: :see_other) if params[SignupBotTrap::HONEYPOT_PARAM].present?
    return too_quick if SignupBotTrap.tripped?(params)

    contest = Contests::StartService.call(attributes: contest_params, consented: analytics_consented?)
    return redirect_to(contest_organiser_path(token: contest.organiser_token), status: :see_other) if contest.persisted?

    show_form(contest)
  end

  def stocks
    expires_in 1.hour
    render json: Rails.cache.fetch(["contests/stocks", I18n.locale, Date.current], expires_in: 1.hour) {
      helpers.asset_picker_json(Contests::Universe.pickable.in_search_order, value: :id)
    }
  end

  private

  def contest_params = params.expect(contest: %i[name length starts_on])

  def too_quick
    flash.now[:alert] = t("contests.new.too_quick")
    show_form(Contests::StartService.draft(contest_params))
  end

  def show_form(contest)
    @page = Contests::NewPage.build(contest: contest)
    render :new, status: :unprocessable_content, formats: :html
  end
end
